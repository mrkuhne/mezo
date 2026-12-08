import Foundation

/// The Testadatok és célok page's server calls over the lenient JSON caller (`RawJSONClient`, the Évad / Súly way).
/// Paths and operation ids are the contract's own. The season calls (preview / apply / create / activate) are
/// `EvadClient`'s — the goal is changed only through the season.
///
/// Writes here: the profile PUT (a full replace — the caller sends the merged whole), a day mark, a card dismissal.
public struct TestadatokClient: Sendable {
    let raw: RawJSONClient

    public init(raw: RawJSONClient) { self.raw = raw }

    public func profile() async throws(PlanFetchError) -> TDProfile {
        try await raw.get("/api/biometrics/profile", operationID: "getBiometricProfile")
    }

    /// Replaces the whole profile — send everything (`TDProfile.merged`), or the omitted fields are wiped.
    public func saveProfile(_ p: TDProfile) async throws(PlanFetchError) -> TDProfile {
        try await raw.send(.put, "/api/biometrics/profile", operationID: "upsertBiometricProfile", body: p)
    }

    /// Today's kcal equation; nil while there is no goal or no profile (the server's `energy` is null).
    public func dayEnergy(date: String) async throws(PlanFetchError) -> TDDayEnergy? {
        let day: TDFuelDay = try await raw.get("/api/fuel/day/\(date)", operationID: "getFuelDay")
        return day.energy
    }

    public func sleepGoal() async throws(PlanFetchError) -> TDSleepGoal {
        try await raw.get("/api/sleep/goal", operationID: "getSleepGoal")
    }

    public func history(limit: Int = 12) async throws(PlanFetchError) -> TDHistory {
        try await raw.get("/api/goals/expenditure/weeks?limit=\(limit)", operationID: "getExpenditureHistory")
    }

    /// The Monday card; nil on 204 (nothing to say, or already dismissed).
    public func weeklyCard() async throws(PlanFetchError) -> TDWeeklyCard? {
        let data = try await raw.sendRaw(.get, "/api/goals/expenditure/weekly-card", operationID: "getExpenditureWeeklyCard")
        return data.isEmpty ? nil : try raw.decodeBody(data)
    }

    public func dismissCard(weekStart: String) async throws(PlanFetchError) {
        _ = try await raw.sendRaw(.post, "/api/goals/expenditure/weekly-card/\(weekStart)/dismiss",
                                  operationID: "dismissExpenditureWeeklyCard")
    }

    /// How the latest learned base came about; nil on 204 (no explained week yet).
    public func explanation() async throws(PlanFetchError) -> TDExplanation? {
        let data = try await raw.sendRaw(.get, "/api/goals/expenditure/explanation", operationID: "getExpenditureExplanation")
        return data.isEmpty ? nil : try raw.decodeBody(data)
    }

    /// Per-day statuses `from…to` (inclusive, at most 56 days, never past yesterday for this page).
    public func days(from: String, to: String) async throws(PlanFetchError) -> [TDIntakeDay] {
        try await raw.get("/api/goals/expenditure/days?from=\(from)&to=\(to)", operationID: "getIntakeDays")
    }

    /// Marks a logged past day complete or incomplete. `.conflict` = no logged intake that day.
    public func mark(date: String, complete: Bool) async throws(PlanFetchError) -> TDMarkResult {
        try await raw.send(.put, "/api/goals/expenditure/days/\(date)/mark", operationID: "setIntakeDayMark",
                           body: TDMarkBody(status: complete ? "complete" : "incomplete"))
    }

    public func clearMark(date: String) async throws(PlanFetchError) -> TDMarkResult {
        try await raw.get(method: .delete, "/api/goals/expenditure/days/\(date)/mark", operationID: "clearIntakeDayMark")
    }
}
