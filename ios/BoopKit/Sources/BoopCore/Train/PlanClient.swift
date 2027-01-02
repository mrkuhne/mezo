import Foundation

/// The block builder's and the weekly review's server calls (mezo-r36n9.83), over `RawJSONClient` — lenient wire
/// types, typed failures. Paths and operation ids are the contract's own (`api/feature/train/*.yml`).
public struct PlanClient: Sendable {
    let raw: RawJSONClient

    public init(raw: RawJSONClient) { self.raw = raw }

    /// The running block (else a planned one); nil when he has none — a real state, not a failure.
    public func runningBlock() async throws(PlanFetchError) -> WireBlock? {
        let blocks: [WireBlock] = try await raw.get("/api/train/mesocycles", operationID: "listMesocycles")
        return blocks.first { $0.status == "active" } ?? blocks.first { $0.status == "planned" }
    }

    /// Boop's workout for today, saved from the chat and not started yet (mezo-r36n9.449); nil when there is none.
    public func boopWorkoutToday() async throws(PlanFetchError) -> ChatAction? {
        struct Wire: Decodable { let action: ChatWireAction? }
        let data = try await raw.sendRaw(.get, "/api/companion/actions/today-workout", operationID: "getTodayChatWorkout")
        return (try? ChatJSON.decoder.decode(Wire.self, from: data))?.action?.action
    }

    public func catalog() async throws(PlanFetchError) -> [WireCatalogItem] {
        try await raw.get("/api/train/exercises", operationID: "getExerciseCatalog")
    }

    /// The owner's per-exercise history, as much as the finder shows (mezo-r36n9.372).
    public func records() async throws(PlanFetchError) -> [FinderRecord] {
        let wire: [WireRecordSummary] = try await raw.get("/api/train/exercise-records", operationID: "getExerciseRecords")
        return wire.map(\.record)
    }

    /// Read-only: where a draft stands against the bands. Nothing is saved.
    public func evaluate(_ request: WireEvaluateRequest) async throws(PlanFetchError) -> WireEvaluation {
        try await raw.send(.post, "/api/train/meso-plans/evaluate", operationID: "evaluateMesoPlan", body: request)
    }

    /// This week's weekly proposal first, then pending tier changes. Opening it generates the week's proposal when due.
    public func weekProposals(blockId: String) async throws(PlanFetchError) -> [WireProposal] {
        try await raw.get("/api/train/mesocycles/\(blockId)/week-proposals", operationID: "listWeekProposals")
    }

    public func decide(blockId: String, proposalId: String, _ request: WireDecisionRequest) async throws(PlanFetchError) -> WireProposal {
        try await raw.send(.post, "/api/train/mesocycles/\(blockId)/week-proposals/\(proposalId)/decisions",
                           operationID: "decideWeekProposal", body: request)
    }

    /// Full-list replace of one template day; the style fields omitted are carried over by the server. In an A–B block
    /// (mezo-r36n9.593) the list goes to every day of the workout; `workoutKey` puts that workout on the day (a new key =
    /// a workout of its own, an empty list = a rest day).
    public func saveDay(blockId: String, dayId: String, workoutKey: String? = nil, _ exercises: [WireExerciseInput]) async throws(PlanFetchError) {
        let query = workoutKey.map { "?workoutKey=\($0)" } ?? ""
        let _: WireDay = try await raw.send(.put, "/api/train/mesocycles/\(blockId)/days/\(dayId)/exercises\(query)",
                                            operationID: "replaceDayExercises", body: exercises)
    }

    public func savePriorities(blockId: String, _ request: WirePrioritiesRequest) async throws(PlanFetchError) {
        let _: WireBlock = try await raw.send(.put, "/api/train/mesocycles/\(blockId)/muscle-priorities",
                                              operationID: "updateMesocycleMusclePriorities", body: request)
    }

    /// The running block's style, techniques switch and weekly review mode (absent = keep).
    public func saveSettings(blockId: String, _ request: WireSettingsRequest) async throws(PlanFetchError) -> WireBlock {
        try await raw.send(.put, "/api/train/mesocycles/\(blockId)/settings", operationID: "updateMesocycleSettings", body: request)
    }

    /// Add / swap suggestions for one day of the block, best fit first, each with the style's prescription (mezo-r36n9.116).
    /// Read-only; a 409 (`TRAIN_RUN_NOT_EDITABLE`) means the block is archived.
    public func suggestions(blockId: String, _ request: WireSuggestionsRequest) async throws(PlanFetchError) -> WireSuggestions {
        try await raw.send(.post, "/api/train/mesocycles/\(blockId)/exercise-suggestions",
                           operationID: "getBlockExerciseSuggestions", body: request)
    }

    /// The draft week's missing complementary movements (coverage hints, mezo-r36n9.114): 0..3 findings, each with at
    /// most one proposed exercise on a named weekday. Read-only advice; a 409 means the block is archived.
    public func coverage(blockId: String, days: [WireCoverageDay]) async throws(PlanFetchError) -> WireCoverage {
        try await raw.send(.post, "/api/train/mesocycles/\(blockId)/coverage", operationID: "getBlockCoverage",
                           body: WireCoverageRequest(days: days))
    }

    // MARK: the new-block intake (mezo-r36n9.113)

    /// Ranked, flawless split candidates for the chosen days — read-only, no AI.
    public func candidates(_ request: WireCandidatesRequest) async throws(PlanFetchError) -> WireCandidates {
        try await raw.send(.post, "/api/train/meso-plans/candidates", operationID: "getMesoPlanCandidates", body: request)
    }

    /// The full plan for the chosen split (the AI picks the exercises). Nothing is saved.
    public func generate(_ request: WireGenerateRequest) async throws(PlanFetchError) -> WireGenerateResponse {
        try await raw.send(.post, "/api/train/meso-plans/generate", operationID: "generateMesoPlan", body: request)
    }

    /// Saves a template exactly as the server generated it; returns its id.
    public func createTemplate(_ template: WireTemplate) async throws(PlanFetchError) -> String {
        struct Created: Decodable { let id: String }
        let created: Created = try await raw.send(.post, "/api/train/meso-templates", operationID: "createMesoTemplate", body: template)
        return created.id
    }

    /// Starts a block from a template. A 409 `SEASON_REQUIRED` means no season covers the start date. `yearBlockId`
    /// names the Éves terv block this run starts; an id the server cannot use falls back to its ±14-day rule.
    public func startTemplate(id: String, startDate: String, status: String,
                              yearBlockId: String? = nil) async throws(PlanFetchError) -> WireBlock {
        try await raw.send(.post, "/api/train/meso-templates/\(id)/start", operationID: "startMesoTemplate",
                           body: WireTemplateStart(startDate: startDate, status: status, yearBlockId: yearBlockId))
    }

    // MARK: the mezociklus lifecycle (mezo-r36n9.177)

    /// Every run he made — running, planned and closed — as the server lists them.
    public func allBlocks() async throws(PlanFetchError) -> [WireBlock] {
        try await raw.get("/api/train/mesocycles", operationID: "listMesocycles")
    }

    /// His saved templates (the reusable plans), each with its run count.
    public func templates() async throws(PlanFetchError) -> [WireTemplate] {
        try await raw.get("/api/train/meso-templates", operationID: "listMesoTemplates")
    }

    /// Makes a planned run the active one (the server closes nothing; a running one must be closed first).
    public func activate(id: String) async throws(PlanFetchError) -> WireBlock {
        try await raw.decodeBody(try await raw.sendRaw(.post, "/api/train/mesocycles/\(id)/activate", operationID: "activateMesocycle"))
    }

    /// Closes (archives) a run with his optional own evaluation — the server freezes the report. Idempotent.
    public func closeBlock(id: String, selfEval: String?) async throws(PlanFetchError) -> WireBlock {
        let path = "/api/train/mesocycles/\(id)/close"
        if let selfEval {
            return try await raw.send(.post, path, operationID: "closeMesocycle", body: WireCloseRequest(selfEval: selfEval))
        }
        return try await raw.decodeBody(try await raw.sendRaw(.post, path, operationID: "closeMesocycle"))
    }

    /// The template a closed run came from (materialized for a legacy run) — start it with `startTemplate`.
    public func rerun(id: String) async throws(PlanFetchError) -> String {
        let r: WireTemplateRef = try await raw.decodeBody(
            try await raw.sendRaw(.post, "/api/train/mesocycles/\(id)/rerun", operationID: "rerunMesocycle"))
        return r.templateId
    }

    /// One server step: closes the running run (with its report) and starts it again today from week 1 with every
    /// phone edit; `updateTemplate` also overwrites its template. 409 `TRAIN_MESO_NOT_ACTIVE` / `SEASON_REQUIRED`.
    public func restart(id: String, updateTemplate: Bool) async throws(PlanFetchError) -> WireBlock {
        try await raw.send(.post, "/api/train/mesocycles/\(id)/restart", operationID: "restartMesocycle",
                           body: WireRestartRequest(updateTemplate: updateTemplate))
    }

    /// Overwrites the run's template with its current state (creates and links one for a legacy run); the template id.
    public func saveToTemplate(id: String) async throws(PlanFetchError) -> String {
        let r: WireTemplateRef = try await raw.decodeBody(
            try await raw.sendRaw(.post, "/api/train/mesocycles/\(id)/save-to-template", operationID: "saveMesocycleToTemplate"))
        return r.templateId
    }

    /// The closed run's report; `aiEvalStatus` `pending` means Boop's evaluation is still being written.
    public func report(id: String) async throws(PlanFetchError) -> WireReport {
        try await raw.get("/api/train/mesocycles/\(id)/report", operationID: "getMesocycleReport")
    }

    /// Replaces a template (the builder's template mode); a running run made from it is not touched.
    public func updateTemplate(id: String, _ template: WireTemplate) async throws(PlanFetchError) -> WireTemplate {
        try await raw.send(.put, "/api/train/meso-templates/\(id)", operationID: "updateMesoTemplate", body: template)
    }

    /// Throws away a block that was never trained, with the template it came from when nothing else used it — no
    /// report, no AI review. A 409 `TRAIN_MESO_DISCARD_HAS_LOGS` means a workout was already logged in it.
    public func discardBlock(id: String) async throws(PlanFetchError) {
        _ = try await raw.sendRaw(.post, "/api/train/mesocycles/\(id)/discard", operationID: "discardMesocycle")
    }

    // MARK: the life cycle (mezo-r36n9.288.28)

    /// Pauses the running run (idempotent). 409 `TRAIN_MESO_NOT_ACTIVE`, or `.dayWorkoutRunning` while a workout runs.
    public func pause(id: String) async throws(PlanFetchError) -> WireBlock {
        try await raw.decodeBody(try await raw.sendRaw(.post, "/api/train/mesocycles/\(id)/pause", operationID: "pauseMesocycle"))
    }

    /// Resumes a paused run in the week it stopped in (the dates move by whole weeks; the pause day = an undo).
    public func resume(id: String) async throws(PlanFetchError) -> WireBlock {
        try await raw.decodeBody(try await raw.sendRaw(.post, "/api/train/mesocycles/\(id)/resume", operationID: "resumeMesocycle"))
    }

    /// Deletes a run in any state; his logged workouts, records and the template stay.
    public func deleteBlock(id: String) async throws(PlanFetchError) {
        _ = try await raw.sendRaw(.delete, "/api/train/mesocycles/\(id)", operationID: "deleteMesocycle")
    }

    /// New weeks and light week. `.rejected("TRAIN_MESO_WEEKS_INVALID")` / `.conflict("TRAIN_MESO_WEEKS_OVERLAP")`.
    public func updateWeeks(id: String, weeks: Int, lightWeek: Int?) async throws(PlanFetchError) -> WireBlock {
        try await raw.send(.put, "/api/train/mesocycles/\(id)/weeks", operationID: "updateMesocycleWeeks",
                           body: WireWeeksRequest(weeks: weeks, lightWeek: lightWeek))
    }

    /// The whole weekly plan of a run that has not started: one week, or two that alternate (mezo-r36n9.593).
    public func savePlan(id: String, _ request: WirePlanRequest) async throws(PlanFetchError) -> WireBlock {
        try await raw.send(.put, "/api/train/mesocycles/\(id)/plan", operationID: "updateMesocyclePlan", body: request)
    }

    /// Renames one day of a run (1–40 characters after trimming); a logged workout keeps its old name.
    public func renameDay(blockId: String, dayId: String, name: String) async throws(PlanFetchError) -> WireBlock {
        try await raw.send(.patch, "/api/train/mesocycles/\(blockId)/days/\(dayId)", operationID: "renameMesocycleDay",
                           body: WireRenameDayRequest(type: name))
    }

    /// Deletes a saved template (soft); runs made from it keep working.
    public func deleteTemplate(id: String) async throws(PlanFetchError) {
        _ = try await raw.sendRaw(.delete, "/api/train/meso-templates/\(id)", operationID: "deleteMesoTemplate")
    }

    // MARK: the Éves terv (mezo-r36n9.113)

    /// The proposed year: rotation, re-dated layout and warnings. Nothing is saved.
    public func yearPlanPreview(_ request: WireYearPlanRequest) async throws(PlanFetchError) -> WireYearPlan {
        try await raw.send(.post, "/api/train/year-plans/preview", operationID: "previewYearPlan", body: request)
    }

    /// Creates the active plan. A 409 `TRAIN_YEAR_PLAN_ACTIVE_EXISTS` means one is active and `replaceActive` was not set.
    public func createYearPlan(_ request: WireYearPlanRequest) async throws(PlanFetchError) -> WireYearPlan {
        try await raw.send(.post, "/api/train/year-plans", operationID: "createYearPlan", body: request)
    }

    /// The active plan, re-dated against today; nil when he has none (404 `TRAIN_YEAR_PLAN_NONE`) — a state, not a failure.
    public func activeYearPlan() async throws(PlanFetchError) -> WireYearPlan? {
        do throws(PlanFetchError) {
            return try await raw.get("/api/train/year-plans/active", operationID: "getActiveYearPlan", as: WireYearPlan.self)
        } catch .notFound {
            return nil
        }
    }

    /// One edit of a block; the whole re-dated plan comes back with its warnings. 409 `TRAIN_YEAR_BLOCK_LOCKED` /
    /// `TRAIN_YEAR_NOTHING_TO_LINK`.
    public func patchYearBlock(id: String, _ patch: WireYearBlockPatch) async throws(PlanFetchError) -> WireYearPlan {
        try await raw.send(.patch, "/api/train/year-plans/blocks/\(id)", operationID: "patchYearBlock", body: patch)
    }

    /// Closes the plan; afterwards there is no active one.
    public func archiveYearPlan(id: String) async throws(PlanFetchError) -> WireYearPlan {
        try await raw.decodeBody(try await raw.sendRaw(.post, "/api/train/year-plans/\(id)/archive", operationID: "archiveYearPlan"))
    }
}

struct WireCloseRequest: Encodable { let selfEval: String }
struct WireRestartRequest: Encodable { let updateTemplate: Bool }
struct WireTemplateRef: Decodable { let templateId: String }
