import SwiftUI
import BoopCore
import BoopDesign

// ATLAS · Porcelán — the sheets of Heti rend: a sport with all its days, the gym's start times, a one-off event.

/// „Kezdés" as a real clock: one tap opens the system wheel, so no time is thirty taps away.
struct PHetTimeRow: View {
    let label: String
    @Binding var time: String
    @Environment(\.dynamicTypeSize) private var typeSize

    private var date: Binding<Date> {
        Binding(get: {
            let p = time.split(separator: ":").compactMap { Int($0) }
            return Calendar.current.date(bySettingHour: p.first ?? 18, minute: p.count > 1 ? p[1] : 0, second: 0, of: Date()) ?? Date()
        }, set: {
            let c = Calendar.current.dateComponents([.hour, .minute], from: $0)
            time = String(format: "%02d:%02d", c.hour ?? 18, c.minute ?? 0)
        })
    }

    var body: some View {
        let big = typeSize.isAccessibilitySize
        let line = big ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 10))
        line {
            Text(label).font(PCFont.bodyStrong).foregroundStyle(PC.ink2).accessibilityHidden(true)
            if !big { Spacer(minLength: 8) }
            DatePicker(label, selection: date.haptic(), displayedComponents: .hourAndMinute)
                .labelsHidden().datePickerStyle(.compact).tint(PC.action)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16).padding(.vertical, 12)
        .frame(minHeight: 64)
        .background { PCRaised() }
    }
}

/// Seven day chips, several at once.
struct PHetDaysPicker: View {
    let chosen: Set<Int>
    let toggle: (Int) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let big = typeSize.isAccessibilitySize
        VStack(alignment: .leading, spacing: 10) {
            Text("Mely napokon?").font(PCFont.bodyStrong).foregroundStyle(PC.ink2).padding(.horizontal, 4).accessibilityAddTraits(.isHeader)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: big ? 4 : 7), spacing: 6) {
                ForEach(0..<7, id: \.self) { d in
                    let on = chosen.contains(d)
                    Button { toggle(d) } label: {
                        Text(hetDayLetters[d]).font(.system(.body, design: .rounded).weight(.semibold))
                            .foregroundStyle(on ? PEdzes.sport.text : PC.ink2).lineLimit(1).minimumScaleFactor(0.5)
                            .frame(maxWidth: .infinity, minHeight: 46)
                            .background { if on { PCPressed(radius: 14, tint: PEdzes.sport) } else { PCRaised(radius: 14) } }
                            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(PCPress())
                    .accessibilityLabel(sportDayNames[d])
                    .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
                }
            }
        }
    }
}

/// A sport's whole week on one sheet: one save for all its days.
struct PSportlapSheet: View {
    let isNew: Bool
    let slots: [SportSlot]
    let gym: [SportPlanGym]
    let save: (SportPlan) async throws -> Void
    let delete: (SportPlan) async throws -> Void
    @State private var plan: SportPlan
    /// As it was opened: nothing „changes" until something does.
    private let saved: SportPlan
    /// The common values: what a day takes when it is chosen, also while none is.
    @State private var terms: SportPlanDay
    @State private var openDay: String?
    @State private var busy = false
    @State private var problem: String?
    /// The delete's own failure: its retry is the delete button, never „Mentés".
    @State private var deleteProblem: String?
    @State private var confirm = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(plan: SportPlan, isNew: Bool, slots: [SportSlot], gym: [SportPlanGym], save: @escaping (SportPlan) async throws -> Void,
         delete: @escaping (SportPlan) async throws -> Void) {
        self.isNew = isNew; self.slots = slots; self.gym = gym; self.save = save; self.delete = delete
        saved = plan
        _plan = State(initialValue: plan); _terms = State(initialValue: plan.common)
    }

    private var used: Set<SportKind> { Set(slots.map(\.sportKind)) }
    private var clash: SportPlanClash? { sportPlanClash(plan, others: slots, gym: gym) }

    var body: some View {
        PCSheetPage(isNew ? "Új sport" : plan.kind.name, scene: TrainScene.sport(plan.kind, label: plan.sport), onClose: { if !busy { dismiss() } }) {
            if isNew { kinds }
            PHetDaysPicker(chosen: plan.chosen) { d in
                plan.toggle(d, falling: terms)
                if plan.days.isEmpty { plan.perDay = false }
            }
            if plan.days.isEmpty {   // why „Mentés" sleeps, where the answer is
                Text("Válassz legalább egy napot.").font(PCFont.body).foregroundStyle(PC.ink2).padding(.horizontal, 4)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if plan.perDay {
                VStack(spacing: PC.gap) { ForEach($plan.days) { $d in dayRow($d) } }
            } else {
                PHetTimeRow(label: "Kezdés", time: common(\.time))
                length(common(\.durationMin))
                PSportMatchPicker(match: common(\.match))
                PSportField(title: "Hol?", prompt: "például: Sportcsarnok", text: common(\.place))
            }
            if plan.days.count > 1, !plan.twiceADay {
                PCSwitchRow("Naponként más", hint: "Minden napnak saját időpontja és helye lehet", isOn: Binding(
                    get: { plan.perDay },
                    set: { on in
                        withAnimation(reduceMotion ? nil : PCMotion.component) {
                            if on { plan.perDay = true; openDay = plan.days.first?.key } else { plan.level(); terms = plan.common }
                        }
                    }))
                .background { PCRaised() }
            }
            if !plan.days.isEmpty, isNew || plan.days != saved.days || clash != nil { PSportEffect(text: effect, clash: clash.map(hetClashLine)) }
            if !isNew {
                PSportTorles(title: "\(saved.kind == .other ? "Sport" : saved.kind.name) törlése", problem: deleteProblem, busy: busy) { confirm = true }
                    .confirmationDialog("Törlöd a heti rendedből?", isPresented: $confirm, titleVisibility: .visible) {
                        PCSystemButton("Törlés", role: .destructive) { Task { await run(deleting: true) { try await delete(saved) } } }
                        PCSystemButton("Mégse", role: .cancel) {}
                    } message: {
                        Text("Minden napja kikerül. Amit eddig rögzítettél, megmarad.")
                    }
            }
        } foot: {
            PCSheetFoot(problem != nil ? "Újra próbálom" : "Mentés", busy: busy, disabled: plan.days.isEmpty || clash?.blocks == true,
                        problem: problem) {
                Task { await run { try await save(plan) } }
            }
        }
        .disabled(busy)
        .onChange(of: plan) { problem = nil; deleteProblem = nil }
        .interactiveDismissDisabled(busy)
        .environment(\.pcSkin, .edzes)
    }

    // MARK: Parts

    private var kinds: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Milyen sport?").font(PCFont.bodyStrong).foregroundStyle(PC.ink2).padding(.horizontal, 4).accessibilityAddTraits(.isHeader)
            NKFlowRow {
                ForEach(SportKind.chips.filter { !used.contains($0) }, id: \.self) { k in
                    PCChip(k == .other ? "Egyéb" : k.name, selected: k == plan.kind) { plan.sport = k.rawValue }
                }
            }
        }
    }

    private func common<T>(_ key: WritableKeyPath<SportPlanDay, T>) -> Binding<T> {
        Binding(get: { terms[keyPath: key] }, set: { v in
            terms[keyPath: key] = v
            plan.setAll { $0[keyPath: key] = v }
        })
    }

    private func length(_ minutes: Binding<Int>) -> some View {
        PCStepper(label: "Hossz", value: hetSpan(minutes.wrappedValue),
                  onDown: { minutes.wrappedValue = max(15, minutes.wrappedValue - 15) },
                  onUp: { minutes.wrappedValue = min(360, minutes.wrappedValue + 15) })
    }

    /// One chosen day under „Naponként más": its values on one line, its controls when it is open.
    private func dayRow(_ d: Binding<SportPlanDay>) -> some View {
        let v = d.wrappedValue
        let open = openDay == v.key
        let line = "\(sportTerms(v))\(v.match ? " · meccs" : "")\(v.place.isEmpty ? "" : " · \(v.place)")"
        return VStack(spacing: PC.gap) {
            Button { withAnimation(reduceMotion ? nil : PCMotion.component) { openDay = open ? nil : v.key } } label: {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(sportDayNames[v.dayOfWeek]).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                        Text(line).font(PCFont.body).foregroundStyle(PC.ink2)
                    }
                    .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 8)
                    PCQuietChevron(open ? "chevron.up" : "chevron.down")
                }
                .padding(.horizontal, 16).padding(.vertical, 12)
                .background { PCRaised(tint: open ? PEdzes.sport : nil) }
                .contentShape(Rectangle())
            }
            .buttonStyle(PCPress())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(sportDayNames[v.dayOfWeek]), \(line)")
            .accessibilityHint(open ? "Összecsukja" : "Kinyitja a beállításait")
            .accessibilityAddTraits(.isButton)
            if open {
                VStack(spacing: PC.gap) {
                    PHetTimeRow(label: "Kezdés", time: d.time)
                    length(d.durationMin)
                    PSportMatchPicker(match: d.match)
                    PSportField(title: "Hol?", prompt: "például: Sportcsarnok", text: d.place)
                }
                .padding(.leading, 14)
                .overlay(alignment: .leading) { Capsule().fill(PEdzes.sport.strong.opacity(0.5)).frame(width: 3) }
            }
        }
    }

    // MARK: Words

    private var effect: String {
        let n = plan.days.count
        var t = n == 1 ? "Mostantól heti egy \(plan.kind.inSentence), \(sportDayOn[min(6, max(0, plan.days[0].dayOfWeek))].lowercased())."
            : !isNew && n == saved.days.count && plan.chosen == saved.chosen ? "Mostantól minden héten így számolok vele."
            : "Mostantól heti \(n) \(plan.kind.inSentence)."
        if let r = sportPlanRest(plan, gym: gym) {
            if r.minutes > 0, r.minutes < 180 {
                t += " \(sportDayOn[r.day]) csak \(hetLength(r.minutes)) jut pihenésre a kondi mellett."
            } else if r.minutes >= 180 {
                t += " A kondi mellett legalább \(hetLength(r.minutes)) pihenő marad."
            }
        }
        return t
    }

    private func run(deleting: Bool = false, _ op: () async throws -> Void) async {
        guard !busy else { return }
        busy = true; problem = nil; deleteProblem = nil
        defer { busy = false }
        do { try await op() } catch {
            if deleting { deleteProblem = hetDeleteProblem(error) } else { problem = sportSaveProblem(error) }
        }
    }
}

/// The delete button with its own failure under it: pressing it again is the retry.
private struct PSportTorles: View {
    let title: String
    let problem: String?
    let busy: Bool
    let action: () -> Void
    var body: some View {
        VStack(spacing: 8) {
            PCSecondaryButton(title, symbol: "trash", destructive: true, action: action).disabled(busy).frame(maxWidth: .infinity)
            if let problem {
                Text(problem).font(PCFont.body).foregroundStyle(PC.worseText).frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true).padding(.horizontal, 4)
            }
        }
    }
}

func hetDeleteProblem(_ error: Error) -> String {
    (error as? PlanFetchError) == .offline ? "Nincs net, ezért nem tudtam törölni. Próbáld újra, ha van kapcsolat."
                                           : "Most nem sikerült törölni. Próbáld újra."
}

/// The gym's weekly start: one time for all its days, or a time for each.
struct PKondiIdoSheet: View {
    let slots: [SportSlot]
    let save: ([HetKondiNap]) async throws -> Void
    @State private var days: [HetKondiNap]
    @State private var perDay: Bool
    @State private var busy = false
    @State private var problem: String?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// As it was opened, and whether a day had no time yet: then what stands here is a proposal.
    private let saved: [HetKondiNap]
    private var proposed: Bool { saved.contains { $0.time == nil } }

    init(days: [HetKondiNap], slots: [SportSlot], save: @escaping ([HetKondiNap]) async throws -> Void) {
        self.slots = slots; self.save = save
        let d = days.sorted { $0.dayOfWeek < $1.dayOfWeek }
        saved = d
        let guess = d.compactMap(\.time).first ?? "07:00"
        _days = State(initialValue: d.map { var x = $0; x.time = x.time ?? guess; return x })
        _perDay = State(initialValue: Set(d.compactMap(\.time)).count > 1)
    }

    private func time(_ i: Int) -> Binding<String> {
        Binding(get: { days.indices.contains(i) ? days[i].time ?? "07:00" : "07:00" }, set: { if days.indices.contains(i) { days[i].time = $0 } })
    }
    private func all(_ t: String) { days = days.map { var d = $0; d.time = t; return d } }
    private var clash: SportPlanClash? { sportGymClash(days.compactMap(\.plan), slots: slots) }

    var body: some View {
        PCSheetPage("Mikor kondizol?", scene: TrainScene.anyWorkout, onClose: { if !busy { dismiss() } }) {
            if perDay {
                VStack(spacing: PC.gap) { ForEach(Array(days.enumerated()), id: \.element.id) { i, d in PHetTimeRow(label: sportDayNames[min(6, max(0, d.dayOfWeek))], time: time(i)) } }
            } else {
                PHetTimeRow(label: "Kezdés", time: Binding(get: { days.first?.time ?? "07:00" }, set: all))
            }
            if proposed {
                Text("Ez csak javaslat, állítsd át a sajátodra.").font(PCFont.body).foregroundStyle(PC.ink2).padding(.horizontal, 4)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if days.count > 1 {
                PCSwitchRow("Naponként más", isOn: Binding(get: { perDay }, set: { on in
                    withAnimation(reduceMotion ? nil : PCMotion.component) {
                        perDay = on
                        if !on { all(days.first?.time ?? "07:00") }
                    }
                }))
                .background { PCRaised() }
            }
            if let clash {
                Text(hetClashLine(clash)).font(PCFont.body).foregroundStyle(PC.worseText).padding(.horizontal, 4)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text("A napokat a mezociklusod adja.").font(PCFont.body).foregroundStyle(PC.ink2).padding(.horizontal, 4)
                .fixedSize(horizontal: false, vertical: true)
        } foot: {
            PCSheetFoot(problem != nil ? "Újra próbálom" : "Mentés", busy: busy, disabled: days.isEmpty, problem: problem) { Task { await run() } }
        }
        .disabled(busy)
        .onChange(of: days) { problem = nil }
        .interactiveDismissDisabled(busy)
        .environment(\.pcSkin, .edzes)
    }

    private func run() async {
        guard !busy else { return }
        busy = true; problem = nil
        defer { busy = false }
        do { try await save(days) } catch { problem = sportSaveProblem(error) }
    }
}

/// A one-off event, new or existing: today's sheet could only delete one.
struct PEsemenySheet: View {
    let isNew: Bool
    let today: String
    let slots: [SportSlot]
    let gym: [SportPlanGym]
    let save: (SportEvent) async throws -> Void
    let delete: (SportEvent) async throws -> Void
    @State private var event: SportEvent
    @State private var busy = false
    @State private var problem: String?
    @State private var deleteProblem: String?
    @State private var calendar = false
    @State private var confirm = false
    @Environment(\.dismiss) private var dismiss

    init(event: SportEvent, isNew: Bool, today: String, slots: [SportSlot], gym: [SportPlanGym], save: @escaping (SportEvent) async throws -> Void,
         delete: @escaping (SportEvent) async throws -> Void) {
        self.isNew = isNew; self.today = today; self.slots = slots; self.gym = gym; self.save = save; self.delete = delete
        _event = State(initialValue: event)
    }

    var body: some View {
        PCSheetPage(isNew ? "Új esemény" : "Esemény", scene: TrainScene.sport(event.sportKind, label: event.sport), onClose: { if !busy { dismiss() } }) {
            PSportKindPicker(selected: event.sportKind) { event.sport = $0.rawValue }
            dayRow
            PHetTimeRow(label: "Kezdés", time: $event.time)
            PCStepper(label: "Hossz", value: hetSpan(event.durationMin),
                      onDown: { event.durationMin = max(15, event.durationMin - 15) }, onUp: { event.durationMin = min(720, event.durationMin + 15) })
            PSportMatchPicker(match: Binding(get: { event.isMatch }, set: { event.kind = $0 ? "match" : "training" }))
            PSportField(title: "Hol?", prompt: "például: Budaörs", text: Binding(get: { event.location ?? "" }, set: { event.location = $0 }))
            if let clash {
                Text(hetClashLine(clash)).font(PCFont.body).foregroundStyle(PC.worseText).padding(.horizontal, 4)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !isNew {
                PSportTorles(title: "Esemény törlése", problem: deleteProblem, busy: busy) { confirm = true }
                    .confirmationDialog("Törlöd ezt az eseményt?", isPresented: $confirm, titleVisibility: .visible) {
                        PCSystemButton("Törlés", role: .destructive) { Task { await run(deleting: true) { try await delete(event) } } }
                        PCSystemButton("Mégse", role: .cancel) {}
                    }
            }
        } foot: {
            PCSheetFoot(problem != nil ? "Újra próbálom" : "Mentés", busy: busy, disabled: clash?.blocks == true, problem: problem) { Task { await run { try await save(event) } } }
        }
        .disabled(busy)
        .onChange(of: event) { problem = nil; deleteProblem = nil }
        .interactiveDismissDisabled(busy)
        .environment(\.pcSkin, .edzes)
    }

    private var clash: SportPlanClash? { sportEventClash(event, slots: slots, gym: gym) }

    private var dayRow: some View {
        PCQuietButton(title: "Melyik napon?", value: hetMonthDay(event.date), symbol: "calendar") { calendar = true }
            .sheet(isPresented: $calendar) {
                // the day of an event is ahead: the system's calendar from today on
                PCSheetPage("Melyik napon?", onClose: { calendar = false }) {
                    DatePicker("Nap", selection: Binding(
                        get: { EdzesFulBuild.date(event.date) ?? Date() },
                        set: { event.date = EdzesFulBuild.ymd($0); calendar = false }).haptic(),
                               in: (EdzesFulBuild.date(today) ?? Date())..., displayedComponents: .date)
                        .datePickerStyle(.graphical).tint(PC.action).environment(\.locale, Locale(identifier: "hu_HU"))
                }
                .environment(\.pcSkin, .edzes).pcSheetStyle([.large])
            }
    }

    private func run(deleting: Bool = false, _ op: () async throws -> Void) async {
        guard !busy else { return }
        busy = true; problem = nil; deleteProblem = nil
        defer { busy = false }
        do { try await op() } catch {
            if deleting { deleteProblem = hetDeleteProblem(error) } else { problem = sportSaveProblem(error) }
        }
    }
}
