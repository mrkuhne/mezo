import SwiftUI
import BoopCore
import BoopDesign

/// Sport → Hét → a recurring slot (`mezo-r36n9.204`, spike `SportSlotSheet`): the twelve sports, the day tiles, start
/// and length steppers, edzés or meccs, the place, the „Ez változik" box (the gap to that day's gym, a same-day clash)
/// and delete. Saving sends the whole rhythm; a failed save keeps the sheet open with what he entered and a retry.
struct SportSlotSheet: View {
    let isNew: Bool
    let others: [SportSlot]
    let week: SportOverview?
    let save: (SportSlot) async throws -> Void
    let delete: (SportSlot) async throws -> Void
    @State var slot: SportSlot
    @State var place: String
    @State var busy = false
    @State var problem: String?
    @Environment(\.dismiss) var dismiss

    init(slot: SportSlot, isNew: Bool, others: [SportSlot], week: SportOverview?,
         save: @escaping (SportSlot) async throws -> Void, delete: @escaping (SportSlot) async throws -> Void) {
        self.isNew = isNew; self.others = others; self.week = week; self.save = save; self.delete = delete
        _slot = State(initialValue: slot)
        _place = State(initialValue: slot.location ?? "")
    }

    var edited: SportSlot { var s = slot; s.location = place; return s }

    /// The face: Porcelán with the „Új kinézet" switch on (`PSportSheets.swift`), else this one.
    var body: some View {
        porcelain
    }

    func run(_ op: () async throws -> Void) async {
        busy = true
        defer { busy = false }
        do {
            try await op()
            problem = nil
        } catch {
            problem = sportSaveProblem(error)
        }
    }
}

/// Sport → Hét → a one-off event (`mezo-r36n9.204`): a new one is entered here (sport, day, start, length, edzés or
/// meccs, place); an existing one opens read-only with delete (the server has no edit for events).
struct SportEventSheet: View {
    let existing: SportEvent?
    let today: String
    let create: (SportEventDraft) async throws -> Void
    let delete: (SportEvent) async throws -> Void
    @State var draft: SportEventDraft
    @State var place = ""
    @State var busy = false
    @State var problem: String?
    @Environment(\.dismiss) var dismiss

    /// `date` pre-fills the new event's day (a caller that knows the day); nil = a week from today.
    init(existing: SportEvent?, today: String, date: String? = nil, create: @escaping (SportEventDraft) async throws -> Void,
         delete: @escaping (SportEvent) async throws -> Void) {
        self.existing = existing; self.today = today; self.create = create; self.delete = delete
        _draft = State(initialValue: SportEventDraft(date: date ?? sportAddDays(today, 7), time: "09:00", durationMin: 120, kind: "match"))
    }

    /// The face: Porcelán with the „Új kinézet" switch on (`PSportSheets.swift`), else this one.
    var body: some View {
        porcelain
    }

    func run(_ op: () async throws -> Void) async {
        busy = true
        defer { busy = false }
        do {
            try await op()
            problem = nil
        } catch {
            problem = sportSaveProblem(error)
        }
    }
}

/// What a failed write says (the sheet stays open; nothing he entered is lost).
func sportSaveProblem(_ error: Error) -> String {
    (error as? PlanFetchError) == .offline
        ? "Nincs net — nem tudtam elmenteni. Amit beírtál, itt marad; próbáld újra, ha van kapcsolat."
        : "Most nem sikerült elmenteni. Amit beírtál, itt marad; próbáld újra."
}

