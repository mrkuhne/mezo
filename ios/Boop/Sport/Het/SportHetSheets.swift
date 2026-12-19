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
        if PorcelanLook.on { porcelain } else { classic }
    }

    private var classic: some View {
        VKSheetFrame(tone: .terheles, eyebrow: isNew ? "Új rendszeres alkalom" : "Rendszeres alkalom",
                     title: isNew ? "Mikor sportolsz?" : sportSlotTitle(slot), scene: TrainScene.sport(SportKind(wire: slot.sport), label: slot.sport)) {
            SportKindCard(title: "Milyen sport?", selected: SportKind(wire: slot.sport)) { slot.sport = $0.rawValue }
            SportFormCard("Melyik nap?") {
                HStack(spacing: 6) {
                    ForEach(0..<7, id: \.self) { d in
                        SportDayTile(text: sportDayTiles[d], on: d == slot.dayOfWeek, label: sportDayNames[d]) { slot.dayOfWeek = d }
                    }
                }
            }
            timeRows
            SportFormCard("Edzés vagy meccs?") { SportMatchToggle(match: Binding(get: { slot.isMatch }, set: { slot.kind = $0 ? "match" : "training" })) }
            SportTextCard(title: "Hol?", prompt: "például: Sportcsarnok", text: $place)
            let effect = sportSlotEffect(edited, others: others, week: week)
            SportEffectCard(text: effect.text, clash: effect.clash)
            if let problem { SportProblemLine(text: problem) }
            VKButton(busy ? "Mentem…" : problem != nil ? "Újra próbálom" : isNew ? "Felveszem" : "Mentés") {
                Task { await run { try await save(edited) } }
            }
            .disabled(busy)
            .padding(.top, 4)
            if !isNew {
                SportDestructiveLine(title: "Alkalom törlése") { Task { await run { try await delete(slot) } } }
                    .disabled(busy)
            }
        }
        #if DEBUG
        // Simulator review: `-sportAutoSave YES` presses the save button once (with `-sportSaveFail YES`: the failed state).
        .task { if UserDefaults.standard.bool(forKey: "sportAutoSave") { await run { try await save(edited) } } }
        #endif
    }

    @ViewBuilder private var timeRows: some View {
        SportStepperCard(label: "Kezdés", value: slot.time, less: "Korábban", more: "Később",
                         down: { slot.time = sportShiftTime(slot.time, by: -15) }, up: { slot.time = sportShiftTime(slot.time, by: 15) })
        SportStepperCard(label: "Hossz", value: sportLength(slot.durationMin), less: "Rövidebb", more: "Hosszabb",
                         down: { slot.durationMin = max(15, slot.durationMin - 15) }, up: { slot.durationMin = min(360, slot.durationMin + 15) })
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
        if PorcelanLook.on { porcelain } else { classic }
    }

    private var classic: some View {
        VKSheetFrame(tone: .terheles, eyebrow: existing == nil ? "Új esemény" : "Egyszeri esemény",
                     title: existing.map(sportEventTitle) ?? "Mikor lesz?", scene: "naptar") {
            if let e = existing { shown(e) } else { form }
            if let problem { SportProblemLine(text: problem) }
            if let e = existing {
                SportDestructiveLine(title: busy ? "Törlöm…" : problem != nil ? "Újra próbálom a törlést" : "Esemény törlése") {
                    Task { await run { try await delete(e) } }
                }
                .disabled(busy)
            } else {
                VKButton(busy ? "Mentem…" : problem != nil ? "Újra próbálom" : "Felveszem") {
                    var d = draft
                    d.location = place
                    Task { await run { try await create(d) } }
                }
                .disabled(busy)
                .padding(.top, 4)
            }
        }
    }

    private func shown(_ e: SportEvent) -> some View {
        VKTintCard(hue: sportBlue, padding: 16) {
            VStack(alignment: .leading, spacing: 8) {
                Text("\(sportEventDateLabel(e.date)) · \(sportEventLine(e))").font(.body).foregroundStyle(VK.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text(sportEventEffect).font(.subheadline).foregroundStyle(sportBlueLight).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder private var form: some View {
        SportKindCard(title: "Milyen sport?", selected: SportKind(wire: draft.sport)) { draft.sport = $0.rawValue }
        SportStepperCard(label: "Melyik nap?", value: sportEventDateLabel(draft.date), less: "Egy nappal korábban", more: "Egy nappal később",
                         down: { if draft.date > today { draft.date = sportAddDays(draft.date, -1) } },
                         up: { if draft.date < sportAddDays(today, 365) { draft.date = sportAddDays(draft.date, 1) } })
        timeRows
        SportFormCard("Edzés vagy meccs?") { SportMatchToggle(match: Binding(get: { draft.kind == "match" }, set: { draft.kind = $0 ? "match" : "training" })) }
        SportTextCard(title: "Hol?", prompt: "például: Sportcsarnok", text: $place)
        SportEffectCard(text: "\(sportEventDateLabel(draft.date).prefix(1).uppercased() + sportEventDateLabel(draft.date).dropFirst()) \(draft.time)-kor \(draft.sportKind.name.lowercased()), \(sportLength(draft.durationMin)). \(sportEventEffect)")
    }

    @ViewBuilder private var timeRows: some View {
        SportStepperCard(label: "Kezdés", value: draft.time, less: "Korábban", more: "Később",
                         down: { draft.time = sportShiftTime(draft.time, by: -15) }, up: { draft.time = sportShiftTime(draft.time, by: 15) })
        SportStepperCard(label: "Hossz", value: sportLength(draft.durationMin), less: "Rövidebb", more: "Hosszabb",
                         down: { draft.durationMin = max(15, draft.durationMin - 15) }, up: { draft.durationMin = min(360, draft.durationMin + 15) })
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

// MARK: - Shared form bits

private struct SportDayTile: View {
    let text: String
    let on: Bool
    let label: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(text).font(.subheadline.weight(on ? .bold : .regular))
                .foregroundStyle(on ? VK.ground : VK.ink)
                .lineLimit(1).minimumScaleFactor(0.5)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(on ? VK.fg : VK.fg.opacity(0.08)))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

private struct SportMatchToggle: View {
    @Binding var match: Bool
    var body: some View {
        VKSegments(["Edzés", "Meccs"], selected: Binding(get: { match ? "Meccs" : "Edzés" }, set: { match = $0 == "Meccs" }))
    }
}
