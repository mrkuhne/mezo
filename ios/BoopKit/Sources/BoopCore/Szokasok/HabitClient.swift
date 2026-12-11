import Foundation

/// Every Szokások call over the lenient JSON caller (`api/feature/habit/habit.yml`, mezo-r36n9.380).
public struct HabitClient: Sendable {
    let raw: RawJSONClient

    public init(raw: RawJSONClient) { self.raw = raw }

    public func day(_ date: String) async throws(PlanFetchError) -> SzDay {
        try await raw.get("/api/habit/day/\(date)", operationID: "getHabitDay")
    }
    public func catalog() async throws(PlanFetchError) -> SzCatalog {
        try await raw.get("/api/habit/catalog", operationID: "getHabitCatalog")
    }
    public func streaks() async throws(PlanFetchError) -> [SzStreak] {
        let r: SzStreaksResponse = try await raw.get("/api/habit/streaks", operationID: "getHabitStreaks")
        return r.chains
    }
    public func check(key: String, date: String) async throws(PlanFetchError) {
        let _: Data = try await raw.sendRaw(.post, "/api/habit/\(key)/check", operationID: "checkHabit",
                                            body: try? JSONEncoder().encode(SzCheckBody(date: date)))
    }
    public func uncheck(key: String, date: String) async throws(PlanFetchError) {
        let _: Data = try await raw.sendRaw(.delete, "/api/habit/\(key)/check?date=\(date)", operationID: "uncheckHabit")
    }
    public func formation(key: String) async throws(PlanFetchError) -> SzFormation {
        try await raw.get("/api/habit/formation/\(key)", operationID: "getHabitFormation")
    }
    public func createChain(title: String, daypart: String) async throws(PlanFetchError) -> SzChainDef {
        try await raw.send(.post, "/api/habit/chain", operationID: "createHabitChain",
                           body: SzChainCreate(title: title, daypart: daypart))
    }
    public func updateChain(id: String, _ patch: SzChainPatch) async throws(PlanFetchError) -> SzChainDef {
        try await raw.send(.patch, "/api/habit/chain/\(id)", operationID: "updateHabitChain", body: patch)
    }
    public func reorder(chainId: String, defIds: [String]) async throws(PlanFetchError) {
        let _: Data = try await raw.sendRaw(.put, "/api/habit/chain/\(chainId)/order", operationID: "reorderHabitChain",
                                            body: try? JSONEncoder().encode(SzReorderBody(defIds: defIds)))
    }
    public func createDef(_ body: SzDefCreate) async throws(PlanFetchError) -> SzDef {
        try await raw.send(.post, "/api/habit/def", operationID: "createHabitDef", body: body)
    }
    public func updateDef(id: String, _ patch: SzDefPatch) async throws(PlanFetchError) -> SzDef {
        try await raw.send(.patch, "/api/habit/def/\(id)", operationID: "updateHabitDef", body: patch)
    }
    public func deleteDef(id: String) async throws(PlanFetchError) {
        let _: Data = try await raw.sendRaw(.delete, "/api/habit/def/\(id)", operationID: "deleteHabitDef")
    }
    public func suggest(chainKey: String?, hint: String?) async throws(PlanFetchError) -> [SzSuggestion] {
        let r: SzSuggestResponse = try await raw.send(.post, "/api/habit/ai/suggest", operationID: "suggestHabits",
                                                      body: SzSuggestBody(chainKey: chainKey, hint: hint))
        return r.suggestions
    }
}
