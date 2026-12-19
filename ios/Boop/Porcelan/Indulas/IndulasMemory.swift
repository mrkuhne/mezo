import Foundation

// The new first run's memory on this device, per user (spec §10): where the flow reopens after the app was closed, the
// answers so far, the plan waiting for a first weigh-in, and when the flow ended (the first days on the Ma page count
// from it). Nothing here goes to the server; a reinstall forgets it and the server's state decides instead.

/// What the device remembers of an unfinished first run.
struct IndulasSaved: Codable, Equatable {
    var page: IndulasPage
    var sex: String?
    var birth: Date
    var heightCm: Double
    var weightKg: Double
    var weightLogged: Bool
    var weightSkipped: Bool
    var trajectory: String
    var targetKg: Double
    /// `TDTempo.allCases` index.
    var tempo: Int
    var activity: String
    var wake: Bool
    var anchorMinute: Int
    var healthSkipped: Bool
    var planApplied: Bool
}

/// The goal chosen without a weigh-in: applied once, after the first one (the first-steps card on the Ma page).
struct IndulasWaitingPlan: Codable, Equatable {
    var trajectory: String
    var targetKg: Double
    var tempo: Int
    var wake: Bool
    var anchorMinute: Int
}

struct IndulasMemory {
    let userId: UUID
    let store: UserDefaults
    init(userId: UUID, store: UserDefaults = .standard) { self.userId = userId; self.store = store }

    private func key(_ name: String) -> String { "atlas.indulas.\(userId).\(name)" }
    private func read<T: Decodable>(_ name: String) -> T? {
        store.data(forKey: key(name)).flatMap { try? JSONDecoder().decode(T.self, from: $0) }
    }
    private func write<T: Encodable>(_ value: T?, _ name: String) {
        if let value, let data = try? JSONEncoder().encode(value) { store.set(data, forKey: key(name)) }
        else { store.removeObject(forKey: key(name)) }
    }

    var saved: IndulasSaved? {
        get { read("saved") }
        nonmutating set { write(newValue, "saved") }
    }
    var waitingPlan: IndulasWaitingPlan? {
        get { read("waitingPlan") }
        nonmutating set { write(newValue, "waitingPlan") }
    }
    var finishedAt: Date? {
        get { store.object(forKey: key("finishedAt")) as? Date }
        nonmutating set { store.set(newValue, forKey: key("finishedAt")) }
    }
    /// At the flow's end: the page and answers go; the waiting plan and the end time stay for the first days.
    func clearFlow() { saved = nil }
}

/// Where the flow opens. The memory is trusted only as far as the server confirms it: no profile means the start,
/// a remembered weigh-in the server does not have means the weight page, a remembered goal it does not have means the
/// plan page. Without a memory (a reinstall) the server's state alone decides.
func indulasStart(saved: IndulasSaved?, hasProfile: Bool, hasWeight: Bool, hasGoal: Bool) -> IndulasPage {
    guard hasProfile else { return .nem }
    let order = IndulasPage.allCases
    func after(_ a: IndulasPage, _ b: IndulasPage) -> Bool { (order.firstIndex(of: a) ?? 0) > (order.firstIndex(of: b) ?? 0) }
    if let s = saved {
        if s.weightLogged, !hasWeight, after(s.page, .suly) { return .suly }
        if s.planApplied, !hasGoal, after(s.page, .terv) { return .terv }
        // the findings are counted from a fresh import: reopening on them goes back to the import
        return s.page == .latom ? .behuzas : s.page
    }
    if !hasWeight { return .suly }
    if !hasGoal { return .cel }
    return .egeszseg
}
