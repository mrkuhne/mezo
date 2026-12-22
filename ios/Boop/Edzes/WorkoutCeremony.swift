import SwiftUI
import BoopCore
import BoopDesign

// MARK: - The closing ceremony (B5, rebuilt in mezo-r36n9.240)

// The owner brought the festive result page back (#153), chose stars worked out from the plan and two steps (#154) and
// approved the look (#157): spec `2026-11-30-boop-unnepi-oldalak-design.md`.
//
//   • **One pass drives everything** (`CeremonyPass`, `CeremonyClock`): 2.7 s from dusk to the settled page. The orb
//     rises and fills, the stars light left to right, then the verdict, the cards and the button arrive. A tap
//     finishes it and does nothing else. Reduce Motion paints the finished page at once.
//   • **The stars, the verdict and the orb's fill are one value** (`WorkoutResult`), worked out on the phone.
//   • **Gold is for the stars and for records**, and for nothing else on this page.
//   • **The verdict never shames**: the ladder ends at „Ez is számít.", and without a counted set it is „Rögzítve.".
//   • **The result is frozen.** The session, the opening time and so every number stay as they were when the page
//     opened; only the kcal may still arrive.
//   • Points, levels and quests stay out: the 2026-11-11 decision still holds for those.

struct WorkoutCeremony: View {
    let session: WorkoutSession
    let hue: Hue
    /// What the workout burned, from the server (mezo-r36n9.170). Step two shows it; nothing is guessed on the phone.
    let energy: WorkoutEnergy?
    /// When the page opened for this workout; in review, when the workout ended.
    let closedAt: Date
    /// Looking at the day's result again (mezo-r36n9.147): settled at once, no haptic, no note.
    let review: Bool
    /// The closing note of this workout; `nil` in review.
    let notes: ClosingNotes?
    /// The room's copy of `editingNote`: nothing of the room's may open over the note sheet.
    @Binding var noteOpen: Bool
    let onDone: () -> Void

    enum Focus { case stars, verdict }

    @Environment(\.accessibilityReduceMotion) var reduceMotion
    /// The first ones, from when the cover opened, are kept: a later redraw of the room changes nothing here.
    @State var facts: WorkoutCeremonyFacts
    @State var pass: CeremonyPass
    @State var details: Bool
    /// The note sheet's own flag. Only the sheet follows it, so closing the sheet can't close the ceremony, which
    /// would end the workout.
    @State var editingNote = false
    /// When „Részletek" was pressed; `nil` when the page opened on step two.
    @State var steppedAt: ContinuousClock.Instant?
    @State var eyebrowHeight: CGFloat = 14
    @AccessibilityFocusState var focus: Focus?

    init(session: WorkoutSession, hue: Hue, energy: WorkoutEnergy?, closedAt: Date, review: Bool,
         notes: ClosingNotes?, noteOpen: Binding<Bool> = .constant(false), onDone: @escaping () -> Void) {
        self.session = session; self.hue = hue; self.energy = energy
        self.closedAt = closedAt; self.review = review; self.notes = notes; self.onDone = onDone
        _noteOpen = noteOpen
        let facts = WorkoutCeremonyFacts(session: session, closedAt: closedAt, review: review)
        let onDetails = CeremonyPreview.step == 2
        _facts = State(initialValue: facts)
        _details = State(initialValue: onDetails)
        _pass = State(initialValue: CeremonyPass(
            total: CeremonyClock.workoutTotal, hapticAt: facts.lastStarLights,
            still: review || onDetails || UIAccessibility.isReduceMotionEnabled,
            silent: review || onDetails || facts.result.stars == nil,
            slow: CeremonyPreview.slow, frozenAt: CeremonyPreview.frozenAt))
    }

    var body: some View {
        GeometryReader { g in
            let safeTop = g.safeAreaInsets.top
            // Without a record card there is room, so the stage itself grows (never wider than the phone).
            let tall = (g.size.height + safeTop) / 860
            let k = min(g.size.width / 340,
                        facts.records.isEmpty ? max(0.86, min(1.24, tall * 1.2)) : max(0.8, min(1, tall)))
            ZStack {
                if PorcelanLook.on { PCGround().ignoresSafeArea() } else { VK.ground.ignoresSafeArea() }
                if PorcelanLook.on {
                    // One page in the new look (the owner, 2026-12-22): no second step to go to or come back from.
                    WorkoutCeremonyDetails(facts: facts, session: session, closedAt: closedAt, energy: energy, notes: notes, review: review, safeTop: safeTop,
                                           pass: pass, onSkip: { pass.skip() }, onNote: { editingNote = true }, onBack: {}, onDone: { leave() })
                } else if details {
                    WorkoutCeremonyDetails(facts: facts, session: session, closedAt: closedAt, energy: energy, notes: notes, review: review, safeTop: safeTop,
                                           onNote: { editingNote = true }, onBack: { go(toDetails: false) }, onDone: { leave() })
                        .transition(reduceMotion ? .opacity : .move(edge: .trailing).combined(with: .opacity))
                } else {
                    stepOne(width: g.size.width, k: k, safeTop: safeTop)
                        .transition(reduceMotion ? .opacity : .move(edge: .leading).combined(with: .opacity))
                }
            }
        }
        .vkScheme()
        .sensoryFeedback(.success, trigger: pass.hapticCount)
        .onChange(of: reduceMotion) { if reduceMotion { pass.skip() } }
        .task { await pass.run() }
        // On the one page the way out arrives with the pass's end: a tap meant to finish the pass, or the double of the
        // one that opened the page, must not press it.
        .onChange(of: pass.settled, initial: true) { if PorcelanLook.on, pass.settled { steppedAt = .now } }
        .sheet(isPresented: $editingNote) {
            if let notes {
                ClosingNoteSheet(initial: notes.saved) { notes.save($0); editingNote = false }
            }
        }
        // Also when the page opens: a ceremony the system closed with its sheet up may have left the room's copy on.
        .onChange(of: editingNote, initial: true) { noteOpen = editingNote }
    }

    func go(toDetails: Bool) {
        // VoiceOver can press the button while the pass still runs: leaving the page finishes it.
        pass.skip()
        steppedAt = toDetails ? .now : nil
        withAnimation(.spring(response: 0.5, dampingFraction: 0.9)) { details = toDetails }
    }

    /// At large text the way out appears right where „Részletek" was: the second half of a quick double tap must not
    /// end the workout, and with it the chance to write the note. A clock, so nothing can leave the way out blocked.
    func leave() {
        if let steppedAt, ContinuousClock.now - steppedAt < .milliseconds(600) { return }
        onDone()
    }

    // MARK: - Step one

    func stepOne(width: CGFloat, k: CGFloat, safeTop: CGFloat) -> some View {
        let stage = CeremonyStage(k: k, hasStars: facts.result.stars != nil)
        let stageTop: CGFloat = 14 + eyebrowHeight + 12
        return ScrollView {
            VStack(spacing: 0) {
                Text(facts.eyebrow)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(VK.ink)
                    .multilineTextAlignment(.center)
                    .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                    .accessibilityLabel(facts.eyebrow)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { eyebrowHeight = $0 }
                    .padding(.top, 14)
                starsElement(height: stage.height + 12).padding(.top, 12)
                verdict
                VStack(spacing: 12) {
                    if !facts.records.isEmpty {
                        WorkoutRecordCard(records: facts.records)
                            .modifier(CeremonyArrival(pass: pass, from: CeremonyClock.record, length: 0.35,
                                                      rise: 20, grow: 0.07,
                                                      glow: VK.terheles.opacity(0.28)))
                    }
                    WorkoutNumbersCard(totals: facts.totals, hue: hue, pass: pass)
                        .modifier(CeremonyArrival(pass: pass, from: CeremonyClock.cards, length: 0.45, fade: 0.35, rise: 18))
                }
                .padding(.top, 22)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 20)
            .frame(maxWidth: .infinity)
            .background(alignment: .top) {
                // The whole painted stage belongs to the page: it scrolls away with it, so no text ever slides over
                // a bright sky.
                CeremonyStageView(stage: stage, ratio: facts.result.ratio, stars: facts.result.stars, hue: hue,
                                  pass: pass, width: width, top: safeTop + stageTop)
                    .padding(.top, -safeTop)
            }
            .nkTopBounceLock()
        }
        .scrollIndicators(.hidden)
        .scrollDisabled(!pass.settled)
        .modifier(VKWStatusVeil(safeTop: safeTop))
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VKWFooter {
                VKButton("Részletek", trailing: "chevron.right") { go(toDetails: true) }
            }
            .modifier(CeremonyArrival(pass: pass, from: CeremonyClock.workoutTotal - 0.3, length: 0.3, rise: 24))
        }
        .overlay {
            // Up from the first frame. A tap anywhere during the pass only finishes it.
            if !pass.settled {
                Color.clear.contentShape(Rectangle()).ignoresSafeArea()
                    .onTapGesture { pass.skip() }
                    .accessibilityHidden(true)
            }
        }
        .task {
            // VoiceOver can only be pointed at the page once the cover is up: a second try if the first came too early.
            for wait in [0.4, 0.8] {
                try? await Task.sleep(for: .seconds(wait))
                guard !Task.isCancelled, focus == nil else { return }
                focus = facts.result.stars == nil ? .verdict : .stars
            }
        }
    }

    /// The stars as one element for VoiceOver, over the drawn stage. Without stars it is only room.
    @ViewBuilder
    func starsElement(height: CGFloat) -> some View {
        if let stars = facts.result.stars {
            Color.clear.frame(height: height)
                .accessibilityElement()
                .accessibilityLabel(starsSpoken(stars))
                .accessibilityFocused($focus, equals: .stars)
        } else {
            Color.clear.frame(height: height).accessibilityHidden(true)
        }
    }

    var verdict: some View {
        VStack(spacing: 6) {
            Text(facts.result.verdict)
                .font(.largeTitle.weight(.bold)).foregroundStyle(VK.ink)
                .multilineTextAlignment(.center)
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($focus, equals: .verdict)
            if let subtitle = facts.subtitle {
                Text(subtitle)
                    .font(.callout).foregroundStyle(VK.ink)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .modifier(CeremonyArrival(pass: pass, from: CeremonyClock.verdict, length: 0.45, rise: 14, grow: 0.06))
    }
}

// MARK: - What the page says

/// A set that beat his own best: not a badge the app hands out. `name` is the exercise it was done with, `label` its
/// level („Hétfői rekord", „Összesített csúcs") and `before` what it beat, both frozen on the set (spec 2026-11-30
/// §5.5). Gold from an older app has neither.
struct WorkoutRecord: Equatable {
    let name: String
    let value: String
    let before: String?
    var label: String? = nil
}

/// One cell of the numbers card.
struct WorkoutTotal: Equatable {
    let value: Int
    let label: String
}

/// Everything the closing page says, worked out once from the frozen session. Only the stars leave skipped exercises
/// out: what he did there still counts in the numbers, the records and the muscles (spec §4.3). A warm-up in a session
/// saved by an old build counts in the totals and the subtitle, as before, but not in the stars or the muscles.
struct WorkoutCeremonyFacts {
    let result: WorkoutResult
    let eyebrow: String
    let subtitle: String?
    let totals: [WorkoutTotal]
    let records: [WorkoutRecord]
    /// By the plan's own muscle keys, for the body map.
    let heat: [NKBodyHeat]
    /// By the name he reads.
    let muscleRows: [WorkoutMuscleRow]

    init(session: WorkoutSession, closedAt: Date, review: Bool) {
        result = WorkoutResult(session)
        let minutes = max(1, Int(closedAt.timeIntervalSince(session.startedAt) / 60))
        eyebrow = review ? "A mai edzésed · \(minutes) perc" : "Edzés lezárva · \(minutes) perc"
        records = Self.records(session)
        subtitle = Self.subtitle(session.progress, records: records.count)
        totals = Self.totals(session.loggedSets)
        heat = Self.heat(session)
        muscleRows = WorkoutResult.muscleRows(session, name: muscleName)
    }

    /// When the last star he earned lights: the haptic's beat.
    var lastStarLights: Double {
        guard let stars = result.stars else { return CeremonyClock.starsEnd }
        return CeremonyClock.workoutLights(Int(stars.rounded(.up)) - 1, stars: stars) ?? CeremonyClock.starsEnd
    }

    private static func records(_ session: WorkoutSession) -> [WorkoutRecord] {
        #if DEBUG
        if let demo = RecordsDemo.closing { return demo }
        #endif
        return session.all.flatMap { e in
            e.logged.filter { $0.verdict == .record }.map { set in
                WorkoutRecord(name: set.carriedFrom ?? e.name,
                              value: [set.kg.map { nkKg($0) }, "\(set.reps)"].compactMap { $0 }.joined(separator: " × "),
                              before: set.recordMark.map { "\(nkKg($0.previousKg)) × \($0.previousReps)" },
                              label: set.recordMark.map(recordTitle))
            }
        }
    }

    /// When every exercise was skipped there are no planned sets to speak of.
    private static func subtitle(_ p: (done: Int, total: Int), records: Int) -> String? {
        guard p.total > 0 else { return records == 0 ? nil : "\(records) új rekord." }
        let sets = p.done >= p.total ? "Mind a \(p.total) szett megvan" : "\(p.done) szett a \(p.total)-ból"
        return records == 0 ? "\(sets)." : "\(sets), és \(records) új rekord."
    }

    /// Without any weight there is nothing to move: no „0 kg" under a bodyweight workout. With no set at all the
    /// three zeros stay.
    private static func totals(_ sets: [SessionSet]) -> [WorkoutTotal] {
        let volume = Int(sets.reduce(0.0) { $0 + ($1.kg ?? 0) * Double($1.reps) }.rounded())
        var out = [WorkoutTotal(value: sets.count, label: "szett"),
                   WorkoutTotal(value: sets.reduce(0) { $0 + $1.reps }, label: "ismétlés")]
        if volume > 0 || sets.isEmpty { out.append(WorkoutTotal(value: volume, label: "kg megmozgatva")) }
        return out
    }

    private static func heat(_ session: WorkoutSession) -> [NKBodyHeat] {
        var sets: [String: Int] = [:]
        for e in session.all { sets[e.muscle, default: 0] += e.logged.count { $0.kind != .warmup } }
        guard let top = sets.values.max(), top > 0 else { return [] }
        return sets.filter { $0.value > 0 }.map { NKBodyHeat(muscle: $0.key, level: Double($0.value) / Double(top)) }
    }
}

// MARK: - Preview switches

/// DEBUG launch arguments of the closing page (they all need `-previewHome edzes`); in a release build they are the
/// plain defaults. `-previewCeremonyState` opens one of the invented workouts below; `-previewCeremonyAt <s>` freezes
/// the pass, `-previewCeremonySlow <n>` slows it n times, `-previewCeremonyStep 2` opens step two, and
/// `-previewCeremonyLateKcal <s>` lets the kcal arrive that many seconds after the page opened.
@MainActor
enum CeremonyPreview {
    #if DEBUG
    private static func number(_ key: String) -> Double? {
        UserDefaults.standard.string(forKey: key).flatMap(Double.init)
    }
    /// Only in the preview app: it replaces the running workout, so it must never reach a signed-in user's own.
    static var state: String? {
        guard UserDefaults.standard.string(forKey: "preview") != nil else { return nil }
        return UserDefaults.standard.string(forKey: "previewCeremonyState")
    }
    static var frozenAt: Double? { number("previewCeremonyAt") }
    static var slow: Double { number("previewCeremonySlow") ?? 1 }
    static var step: Int { number("previewCeremonyStep").map { Int($0) } ?? 1 }
    static var lateKcal: Double { number("previewCeremonyLateKcal") ?? 0 }

    private typealias Sets = [(kg: Double?, reps: Int)]
    private struct Row {
        var name: String, muscle: String
        var plan: Sets, done: Sets
        var best: (kg: Double, reps: Int)?
        var skip = false
    }
    private static func same(_ n: Int, _ kg: Double?, _ reps: Int) -> Sets { Array(repeating: (kg, reps), count: n) }

    /// An invented workout: `eros` (also the review, `visszanezes`), `rendben`, `testsuly`, `ures`, `kihagyott`.
    static func session(_ state: String) -> WorkoutSession {
        switch state {
        case "rendben":
            build(minutes: 41, [
                Row(name: "Bench Press", muscle: "chest", plan: same(4, 80, 8), done: same(4, 77.5, 7)),
                Row(name: "Overhead Press", muscle: "shoulders", plan: same(4, 45, 8), done: same(4, 40, 8)),
                Row(name: "Cable Fly", muscle: "chest", plan: same(4, 20, 12), done: same(2, 17.5, 10)),
                Row(name: "Triceps Pushdown", muscle: "triceps", plan: same(4, 30, 12), done: []),
            ])
        case "testsuly":
            build(minutes: 38, [
                Row(name: "Push-Up", muscle: "chest", plan: same(5, nil, 12), done: same(5, nil, 12)),
                Row(name: "Inverted Row", muscle: "back", plan: same(5, nil, 12), done: same(5, nil, 12)),
                Row(name: "Bodyweight Squat", muscle: "quads", plan: same(5, nil, 12), done: same(5, nil, 12)),
            ])
        case "ures":
            build(minutes: 1, [Row(name: "Back Squat", muscle: "quads", plan: same(16, 90, 8), done: [])])
        case "kihagyott":
            build(minutes: 12, [
                Row(name: "Barbell Row", muscle: "back", plan: same(4, 80, 8), done: [(85, 8), (80, 8)],
                    best: (82.5, 8), skip: true),
                Row(name: "Hammer Curl", muscle: "biceps", plan: same(3, 16, 12), done: [], skip: true),
            ])
        default:
            build(minutes: 64, [
                Row(name: "Barbell Row", muscle: "back", plan: same(4, 85, 8),
                    done: [(85, 8), (82.5, 8), (80, 8), (80, 7)], best: (82.5, 8)),
                Row(name: "Weighted Pull-Up", muscle: "back", plan: same(3, 12.5, 8),
                    done: [(12.5, 8), (10, 8), (10, 7)], best: (10, 8)),
                Row(name: "Face Pull", muscle: "shoulders", plan: same(3, 25, 15), done: same(3, 25, 14)),
                Row(name: "Hammer Curl", muscle: "biceps", plan: same(3, 16, 12), done: same(3, 16, 11)),
                Row(name: "Incline Curl", muscle: "biceps", plan: same(3, 12, 12), done: same(1, 12, 12)),
            ])
        }
    }

    private static func build(minutes: Double, _ rows: [Row]) -> WorkoutSession {
        let planned = rows.map { row in
            PlannedExercise(id: UUID(), name: row.name, muscle: row.muscle, type: .compound,
                            sets: row.plan.map { PrescribedSet(kind: .working, targetKg: $0.kg, targetReps: $0.reps) },
                            warmupCount: 0, workingCount: row.plan.count, repMin: 8, repMax: 12, targetRIR: 2,
                            lastWeek: row.best.map { LastWeekSet(weightKg: $0.kg, reps: $0.reps, rir: 2) })
        }
        let start = Date().addingTimeInterval(-minutes * 60 - 1)
        var s = WorkoutSession(TodayWorkout(exercises: planned), startedAt: start)
        for (row, e) in zip(rows, planned) {
            if !row.done.isEmpty { _ = s.switchTo(e.id) }
            for set in row.done { _ = s.log(kg: set.kg, reps: set.reps, rir: nil, now: start) }
            if row.skip { _ = s.skip(e.id) }
        }
        return s
    }
    #else
    static let frozenAt: Double? = nil
    static let slow = 1.0
    static let step = 1
    #endif
}
