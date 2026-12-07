import SwiftUI
import BoopCore
import BoopDesign

// The Edzés tab's live sub-pages (`mezo-r36n9.288.6`): the containers that feed the spike's Heti terv and Egyedi edzés
// pages from the server and write back through the existing sport schedule store and the gym-schedule / custom-workout
// client. The pages themselves stay pure views (`EdzesFulWeekPlan.swift`).

private struct EdzesVilagosKey: EnvironmentKey { static let defaultValue = false }

extension EnvironmentValues {
    /// The Világos shell's Edzés tab: `EdzesRoom` shows its new face (S4) instead of the Napkelte area page.
    var edzesVilagos: Bool {
        get { self[EdzesVilagosKey.self] }
        set { self[EdzesVilagosKey.self] = newValue }
    }
}

/// The in-place pages over the Edzés tab.
enum EdzesFulLayer: Equatable { case start, plan, custom }

// MARK: - Heti terv (pure builder)

extension EdzesFulBuild {
    static let dayLetters = ["H", "K", "Sze", "Cs", "P", "Szo", "V"]

    static func weekTitle(offset: Int) -> String {
        switch offset {
        case 0: "Ez a hét"
        case 1: "Jövő hét"
        case -1: "Múlt hét"
        case let n where n > 1: "\(n) hét múlva"
        default: "\(-offset) hete"
        }
    }

    /// „december 7–13." or „november 30 – december 6.".
    static func weekRange(_ dates: [String]) -> String {
        guard let first = dates.first.flatMap(date), let last = dates.last.flatMap(date) else { return "" }
        let a = calendar.dateComponents([.month, .day], from: first)
        let b = calendar.dateComponents([.month, .day], from: last)
        let m1 = months[(a.month ?? 1) - 1], m2 = months[(b.month ?? 1) - 1]
        return a.month == b.month ? "\(m1) \(a.day ?? 0)–\(b.day ?? 0)."
                                  : "\(m1) \(a.day ?? 0) – \(m2) \(b.day ?? 0)."
    }

    /// „H, Sze, P · 17:30" when every time is the same, else „H 17:30 · Sze 18:00".
    static func gymTimesLine(_ slots: [WireGymSlot]) -> String? {
        let sorted = slots.sorted { ($0.dayOfWeek, $0.time) < ($1.dayOfWeek, $1.time) }
        guard !sorted.isEmpty else { return nil }
        let letter = { (s: WireGymSlot) in dayLetters[safe: s.dayOfWeek] ?? "" }
        if Set(sorted.map(\.time)).count == 1 {
            return sorted.map(letter).joined(separator: ", ") + " · " + sorted[0].time
        }
        return sorted.map { "\(letter($0)) \($0.time)" }.joined(separator: " · ")
    }

    /// The Heti terv page for the week `offset` weeks from today: the mezociklus's sessions (this week, from the
    /// overview), the weekly gym times for other weeks or when no mezociklus plans that day, the weekly sports and the
    /// one-off sport events.
    static func weekPlan(offset: Int, today: String, overview: SportOverview?, gymSlots: [WireGymSlot],
                         sportSlots: [SportSlot], events: [SportEvent], mezo: EdzesFulMezo?,
                         gymDone: Set<String>) -> EdzesFulWeekPlanModel {
        let dates = weekDates(of: shifted(today, days: 7 * offset))
        var gymCount = 0, sportCount = 0
        let days: [EdzesFulPlanDay] = dates.enumerated().map { i, d in
            var items: [EdzesFulPlanItem] = []
            let lanes = overview?.days.first { $0.date == d }?.gym.filter { $0.state != "SKIPPED" } ?? []
            if !lanes.isEmpty {
                for (n, lane) in lanes.enumerated() {
                    let detail = [lane.time, lane.durationMin.map { "\($0) perc" }].compactMap { $0 }.joined(separator: " · ")
                    items.append(.init(id: "mezo-\(d)-\(n)", kind: .gym, title: lane.label ?? "Edzés",
                                       detail: detail.isEmpty ? "edzőterem" : detail, source: "mezociklus",
                                       done: lane.state == "DONE" || gymDone.contains(d)))
                }
            } else {
                for slot in gymSlots where slot.dayOfWeek == i {
                    items.append(.init(id: "gym-\(slot.id)", kind: .gym, title: "Edzőterem", detail: slot.time,
                                       source: "minden héten", done: gymDone.contains(d)))
                }
            }
            gymCount += items.count
            for slot in sportSlots where slot.dayOfWeek == i {
                items.append(.init(id: "slot-\(slot.id ?? "\(i)-\(slot.time)")", kind: .sport, title: slot.sportKind.name,
                                   detail: "\(slot.time) · \(slot.durationMin) perc", source: "minden héten",
                                   done: lane(overview, d, sport: true) && d < today))
            }
            for e in events where e.date == d {
                items.append(.init(id: "event-\(e.id)", kind: .sport, title: e.sportKind.name,
                                   detail: "\(e.time) · \(e.durationMin) perc", source: "csak ezen a héten",
                                   done: lane(overview, d, sport: true) && d < today))
            }
            sportCount += items.filter { $0.kind == .sport }.count
            return EdzesFulPlanDay(date: d, title: weekdayIndex(d).map { dayNames[$0].prefix(1).uppercased() + dayNames[$0].dropFirst() } ?? d, isToday: d == today, isPast: d < today,
                                   items: items)
        }
        let summary = gymCount + sportCount == 0 ? "Még üres a hét"
            : [gymCount > 0 ? "\(gymCount) edzés" : nil, sportCount > 0 ? "\(sportCount) sport" : nil]
                .compactMap { $0 }.joined(separator: " · ")
        return EdzesFulWeekPlanModel(weekTitle: weekTitle(offset: offset), weekRange: weekRange(dates), mezo: mezo,
                                     gymTimes: gymTimesLine(gymSlots), days: days, summary: summary)
    }

    private static func lane(_ overview: SportOverview?, _ date: String, sport: Bool) -> Bool {
        overview?.days.first { $0.date == date }?.sport.contains { $0.state == "DONE" } ?? false
    }

    /// The Egyedi edzés card of one own workout.
    static func customWorkout(_ w: WireCustomWorkout) -> EdzesFulCustomWorkout {
        let sets = w.exercises.reduce(0) { $0 + $1.workingSets }
        let detail = w.exercises.isEmpty ? "Még nincs benne gyakorlat"
            : "\(w.exercises.count) gyakorlat · \(sets) sorozat"
        return EdzesFulCustomWorkout(id: w.id, name: w.name.isEmpty ? "Saját edzés" : w.name, detail: detail,
                                     muscles: focus(w.exercises.map(\.muscle)) ?? "")
    }
}

// MARK: - Heti terv (container)

struct EdzesFulPlanLayer: View {
    var onBack: () -> Void
    var mezo: EdzesFulMezo?
    var onBuild: () -> Void
    var onOpenMezo: () -> Void

    @Environment(\.planClient) private var plan
    @Environment(SportStore.self) private var sport: SportStore?
    @State private var offset = 0
    @State private var gymSlots: [WireGymSlot] = []
    /// The weekly gym times arrived: the sheet saves a full replace, so it never opens on an unknown list.
    @State private var gymLoaded = false
    @State private var gymSheet: Int?
    @State private var slotSheet: SlotSheet?
    @State private var eventSheet: EventSheet?
    @State private var toast: String?

    private struct SlotSheet: Identifiable { var id: String { slot.id ?? "new-\(slot.dayOfWeek)" }; var slot: SportSlot; var isNew: Bool }
    private struct EventSheet: Identifiable { var id: String { existing?.id ?? "new-\(date)" }; var existing: SportEvent?; var date: String }

    private var today: String { sport?.week?.today ?? EdzesFulBuild.ymd(Date()) }

    private var model: EdzesFulWeekPlanModel {
        EdzesFulBuild.weekPlan(offset: offset, today: today, overview: offset == 0 ? sport?.week : nil,
                               gymSlots: gymSlots, sportSlots: sport?.schedule.slots ?? [],
                               events: sport?.schedule.events ?? [], mezo: mezo, gymDone: [])
    }

    var body: some View {
        EdzesFulWeekPlanPage(model: model, onBack: onBack,
                             onWeek: { delta in withAnimation(.smooth(duration: 0.25)) { offset = max(-4, min(8, offset + delta)) } },
                             onMezo: onOpenMezo, onBuild: onBuild,
                             onGymTimes: { openGym(-1) },
                             onAdd: add, onItem: open)
            .task { await loadGym(); await sport?.schedule.load() }
            .sheet(item: Binding(get: { gymSheet.map(GymDay.init) }, set: { gymSheet = $0?.day })) { d in
                EdzesFulGymTimesSheet(slots: gymSlots, focusDay: d.day >= 0 ? d.day : nil) { inputs in
                    guard let plan else { throw PlanFetchError.offline }
                    gymSlots = try await plan.putGymSchedule(inputs)
                    gymSheet = nil
                    toast = "Elmentve — ezekben az időkben mész edzeni"
                }
                .presentationDetents([.large])
                .presentationBackground(VK.ground)
            }
            .sheet(item: $slotSheet) { s in
                SportSlotSheet(slot: s.slot, isNew: s.isNew, others: sport?.schedule.slots ?? [], week: sport?.week,
                               save: { edited in
                                   guard let schedule = sport?.schedule else { throw PlanFetchError.server }
                                   try await schedule.save(edited)
                                   slotSheet = nil
                                   toast = s.isNew ? "Felvettem — minden héten ott lesz" : "Elmentve — mostantól így lesz"
                               },
                               delete: { old in
                                   guard let schedule = sport?.schedule else { throw PlanFetchError.server }
                                   try await schedule.delete(old)
                                   slotSheet = nil
                                   toast = "Törölve a heti rendből"
                               })
                    .presentationBackground(NK.ground)
                    .presentationCornerRadius(34)
                    .presentationDragIndicator(.visible)
            }
            .sheet(item: $eventSheet) { e in
                SportEventSheet(existing: e.existing, today: today, date: e.date,
                                create: { draft in
                                    guard let schedule = sport?.schedule else { throw PlanFetchError.server }
                                    try await schedule.addEvent(draft)
                                    eventSheet = nil
                                    toast = "Felvettem — csak erre a napra"
                                },
                                delete: { ev in
                                    guard let schedule = sport?.schedule else { throw PlanFetchError.server }
                                    try await schedule.deleteEvent(ev)
                                    eventSheet = nil
                                    toast = "Törölve — az esemény kikerült"
                                })
                    .presentationBackground(NK.ground)
                    .presentationCornerRadius(34)
                    .presentationDragIndicator(.visible)
            }
            .overlay(alignment: .bottom) { EdzesFulToast(text: $toast) }
    }

    private struct GymDay: Identifiable { var day: Int; var id: Int { day } }

    private func loadGym() async {
        guard let plan else { return }
        if let slots = try? await plan.gymSchedule() { gymSlots = slots; gymLoaded = true }
    }

    /// Opens „Mikor mész edzeni" (−1 = no day in focus) once the current times are known; otherwise one more try.
    private func openGym(_ day: Int) {
        if gymLoaded { gymSheet = day; return }
        Task {
            await loadGym()
            if gymLoaded { gymSheet = day } else { toast = "Most nem érem el az edzésidőidet — próbáld újra kicsit később." }
        }
    }

    private func weekday(of date: String) -> Int { EdzesFulBuild.weekdayIndex(date) ?? 0 }

    private func add(_ day: EdzesFulPlanDay, _ kind: EdzesFulWeekPlanPage.AddKind) {
        switch kind {
        case .gym: openGym(weekday(of: day.date))
        case .sportWeekly:
            var slot = sportNewSlot()
            slot.dayOfWeek = weekday(of: day.date)
            slotSheet = SlotSheet(slot: slot, isNew: true)
        case .sportOnce: eventSheet = EventSheet(existing: nil, date: day.date)
        }
    }

    private func open(_ item: EdzesFulPlanItem) {
        if item.id.hasPrefix("mezo-") { onOpenMezo(); return }
        if item.id.hasPrefix("gym-") {
            let id = String(item.id.dropFirst(4))
            openGym(gymSlots.first { $0.id == id }?.dayOfWeek ?? -1)
            return
        }
        if item.id.hasPrefix("slot-"), let slot = sport?.schedule.slots?.first(where: { "slot-\($0.id ?? "")" == item.id }) {
            slotSheet = SlotSheet(slot: slot, isNew: false); return
        }
        if item.id.hasPrefix("event-"), let e = sport?.schedule.events?.first(where: { "event-\($0.id)" == item.id }) {
            eventSheet = EventSheet(existing: e, date: e.date)
        }
    }
}

/// „Mikor mész edzeni": the seven days, each switched on with its time. Saving replaces the weekly gym times.
struct EdzesFulGymTimesSheet: View {
    let save: ([WireGymSlotInput]) async throws -> Void
    /// A second (third …) time on the same day: the sheet edits one per day, the rest ride along unchanged while
    /// that day stays on.
    private let extras: [WireGymSlotInput]
    @State private var on: [Bool]
    @State private var times: [Date]
    @State private var busy = false
    @State private var problem: String?
    @Environment(\.dismiss) private var dismiss

    private static let names = ["Hétfő", "Kedd", "Szerda", "Csütörtök", "Péntek", "Szombat", "Vasárnap"]

    init(slots: [WireGymSlot], focusDay: Int?, save: @escaping ([WireGymSlotInput]) async throws -> Void) {
        self.save = save
        var on = Array(repeating: false, count: 7)
        var times = Array(repeating: Self.date("17:30"), count: 7)
        var extras: [WireGymSlotInput] = []
        for s in slots.sorted(by: { $0.time < $1.time }) where (0..<7).contains(s.dayOfWeek) {
            if on[s.dayOfWeek] { extras.append(WireGymSlotInput(dayOfWeek: s.dayOfWeek, time: s.time)); continue }
            on[s.dayOfWeek] = true; times[s.dayOfWeek] = Self.date(s.time)
        }
        self.extras = extras
        if let focusDay, (0..<7).contains(focusDay) { on[focusDay] = true }
        _on = State(initialValue: on); _times = State(initialValue: times)
    }

    private static func date(_ hhmm: String) -> Date {
        let p = hhmm.split(separator: ":").compactMap { Int($0) }
        return Calendar.current.date(bySettingHour: p.first ?? 17, minute: p.dropFirst().first ?? 30, second: 0, of: Date()) ?? Date()
    }

    private static func hhmm(_ d: Date) -> String {
        let c = Calendar.current.dateComponents([.hour, .minute], from: d)
        return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Kapcsold be a napokat, amikor edzőterembe mész, és add meg, hánykor.")
                        .font(.subheadline).foregroundStyle(VK.ink2)
                    VKCard(padding: 6) {
                        VStack(spacing: 0) {
                            ForEach(0..<7, id: \.self) { i in
                                HStack(spacing: 10) {
                                    Text(Self.names[i]).foregroundStyle(VK.ink)
                                    Spacer(minLength: 4)
                                    if on[i] {
                                        DatePicker("", selection: $times[i], displayedComponents: .hourAndMinute)
                                            .labelsHidden()
                                            .accessibilityLabel("\(Self.names[i]) kezdés")
                                    }
                                    Toggle(Self.names[i], isOn: $on[i]).labelsHidden().tint(VKHue.terheles.strong)
                                }
                                .padding(.horizontal, 12).padding(.vertical, 8)
                                if i < 6 { Divider().overlay(VK.track) }
                            }
                        }
                    }
                    if let problem { Text(problem).font(.footnote).foregroundStyle(VK.worse) }
                }
                .padding(20)
            }
            .navigationTitle("Mikor mész edzeni")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Mégse") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Mentés") {
                        busy = true; problem = nil
                        let inputs = (0..<7).filter { on[$0] }.map { WireGymSlotInput(dayOfWeek: $0, time: Self.hhmm(times[$0])) }
                            + extras.filter { on[$0.dayOfWeek] }
                        Task {
                            do { try await save(inputs) } catch { problem = "Most nem sikerült elmenteni. Próbáld újra." }
                            busy = false
                        }
                    }
                    .disabled(busy)
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}

// MARK: - Egyedi edzés (container)

struct EdzesFulCustomLayer: View {
    var onBack: () -> Void
    /// Starts the own workout through the room's existing start path (its id is the template session id).
    var onStart: (String) -> Void

    @Environment(\.planClient) private var plan
    @State private var workouts: [WireCustomWorkout]?
    @State private var problem: String?
    @State private var editing: Editing?
    @State private var toast: String?

    private struct Editing: Identifiable { var id: String { workout?.id ?? "new" }; var workout: WireCustomWorkout? }

    var body: some View {
        ZStack(alignment: .bottom) {
            EdzesFulCustomPage(workouts: (workouts ?? []).map(EdzesFulBuild.customWorkout), onBack: onBack,
                               onStart: { onStart($0.id) },
                               onEdit: { w in editing = Editing(workout: workouts?.first { $0.id == w.id }) },
                               onNew: { editing = Editing(workout: nil) })
            if workouts == nil || problem != nil {
                VStack(spacing: 10) {
                    if let problem {
                        Text(problem).font(.subheadline).foregroundStyle(VK.ink2).multilineTextAlignment(.center)
                        Button("Újra") { Task { await load() } }.buttonStyle(.bordered).tint(VKHue.terheles.strong)
                    } else {
                        ProgressView().tint(VK.ink2)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(20)
                .background { VKCardBackground() }
                .padding(.horizontal, 16)
                .padding(.bottom, 240)
            }
        }
        .task { await load() }
        .sheet(item: $editing) { e in
            EdzesFulCustomEditor(workout: e.workout,
                                 save: { name, exercises in
                                     guard let plan else { throw PlanFetchError.offline }
                                     let body = WireCustomWorkoutUpsert(name: name, exercises: exercises)
                                     if let id = e.workout?.id {
                                         _ = try await plan.updateCustomWorkout(id: id, body)
                                     } else {
                                         _ = try await plan.createCustomWorkout(body)
                                     }
                                     editing = nil
                                     toast = "Elmentve"
                                     await load()
                                 },
                                 delete: e.workout.map { w in {
                                     guard let plan else { throw PlanFetchError.offline }
                                     try await plan.deleteCustomWorkout(id: w.id)
                                     editing = nil
                                     toast = "Törölve"
                                     await load()
                                 } })
                .presentationBackground(VK.ground)
        }
        .overlay(alignment: .bottom) { EdzesFulToast(text: $toast) }
    }

    private func load() async {
        guard let plan else { problem = "A saját edzéseidet most nem érem el."; return }
        do { workouts = try await plan.customWorkouts(); problem = nil }
        catch .offline { problem = workouts == nil ? "Nincs net — a saját edzéseid akkor jönnek, ha újra elérem a szervert." : nil }
        catch { problem = workouts == nil ? "A szerver most nem adta oda a saját edzéseidet." : nil }
    }
}

/// Name + exercises of one own workout; exercises come from the catalogue (3 × 8–12 working sets each).
struct EdzesFulCustomEditor: View {
    let save: (String, [WireExerciseInput]) async throws -> Void
    let delete: (() async throws -> Void)?
    @State private var name: String
    @State private var exercises: [WireExerciseInput]
    @State private var picking = false
    @State private var busy = false
    @State private var problem: String?
    @Environment(\.dismiss) private var dismiss

    init(workout: WireCustomWorkout?, save: @escaping (String, [WireExerciseInput]) async throws -> Void,
         delete: (() async throws -> Void)?) {
        self.save = save; self.delete = delete
        _name = State(initialValue: workout?.name ?? "")
        _exercises = State(initialValue: workout?.exercises.map(\.asInput) ?? [])
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Név") {
                    TextField("Például: Gyors felsőtest", text: $name)
                }
                Section("Gyakorlatok") {
                    ForEach(Array(exercises.enumerated()), id: \.offset) { _, e in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(e.name).font(.body)
                            Text("\(e.workingSets) × \(e.repMin)–\(e.repMax)").font(.footnote).foregroundStyle(VK.ink3)
                        }
                    }
                    .onDelete { exercises.remove(atOffsets: $0) }
                    Button { picking = true } label: { Label("Gyakorlat hozzáadása", systemImage: "plus") }
                        .tint(VKHue.terheles.light)
                }
                if let delete {
                    Section {
                        Button("Edzés törlése", role: .destructive) {
                            busy = true
                            Task {
                                do { try await delete() } catch { problem = "Most nem sikerült törölni." }
                                busy = false
                            }
                        }
                    }
                }
                if let problem { Section { Text(problem).foregroundStyle(VK.worse) } }
            }
            .scrollContentBackground(.hidden)
            .background(VK.ground)
            .navigationTitle(delete == nil ? "Új saját edzés" : "Saját edzés")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Mégse") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Mentés") {
                        busy = true; problem = nil
                        let trimmed = name.trimmingCharacters(in: .whitespaces)
                        Task {
                            do { try await save(trimmed, exercises) } catch { problem = "Most nem sikerült elmenteni." }
                            busy = false
                        }
                    }
                    .disabled(busy || name.trimmingCharacters(in: .whitespaces).isEmpty || exercises.isEmpty)
                }
            }
            .sheet(isPresented: $picking) {
                EdzesFulCatalogPicker(taken: Set(exercises.map { $0.name.lowercased() })) { item in
                    exercises.append(.own(name: item.name, muscle: item.muscle ?? "", type: item.type, catalogId: item.id))
                    picking = false
                }
                .presentationBackground(VK.ground)
            }
        }
        .preferredColorScheme(.dark)
    }
}

/// A searchable list of the exercise catalogue.
struct EdzesFulCatalogPicker: View {
    let taken: Set<String>
    let onPick: (WireCatalogItem) -> Void
    @Environment(\.planClient) private var plan
    @State private var items: [WireCatalogItem]?
    @State private var query = ""
    @State private var failed = false

    private var shown: [WireCatalogItem] {
        let all = (items ?? []).filter { !taken.contains($0.name.lowercased()) }
        let q = query.trimmingCharacters(in: .whitespaces)
        return q.isEmpty ? all : all.filter { $0.name.localizedCaseInsensitiveContains(q) || ($0.muscle ?? "").localizedCaseInsensitiveContains(q) }
    }

    var body: some View {
        NavigationStack {
            Group {
                if items == nil && !failed {
                    ProgressView().tint(VK.ink2).frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if failed {
                    Text("A gyakorlatlistát most nem érem el.").foregroundStyle(VK.ink2)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List(shown, id: \.id) { item in
                        Button { onPick(item) } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.name).foregroundStyle(VK.ink)
                                if let m = EdzesFulBuild.focus([item.muscle ?? ""]) {
                                    Text(m).font(.footnote).foregroundStyle(VK.ink3)
                                }
                            }
                        }
                    }
                    .scrollContentBackground(.hidden)
                    .searchable(text: $query, prompt: "Keresés")
                }
            }
            .background(VK.ground)
            .navigationTitle("Gyakorlat")
            .navigationBarTitleDisplayMode(.inline)
        }
        .preferredColorScheme(.dark)
        .task {
            guard let plan else { failed = true; return }
            do { items = try await plan.catalog().sorted { $0.name < $1.name } } catch { failed = true }
        }
    }
}

/// A short confirmation at the bottom of a sub-page that fades by itself.
struct EdzesFulToast: View {
    @Binding var text: String?
    var body: some View {
        if let text {
            Text(text).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                .padding(.horizontal, 18).padding(.vertical, 12)
                .background(Capsule().fill(.black.opacity(0.75)))
                .padding(.bottom, 40)
                .transition(.opacity)
                .task(id: text) {
                    try? await Task.sleep(for: .seconds(2.4))
                    withAnimation { self.text = nil }
                }
                .accessibilityAddTraits(.isStaticText)
        }
    }
}
