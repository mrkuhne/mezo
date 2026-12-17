import SwiftUI
import BoopCore
import BoopDesign

/// **Eligazítás** in Atlas · Zúzmara (mezo-r36n9.439): the screen between „Indítás" and the first set — the same
/// inputs and acts as `WorkoutBriefing` (the room presents this one when the look is on), on the frost ground: the
/// day's name over the time range and the counts, the day's exercises as the route up the Edzés window, the picked
/// exercise with its sets, reps and rest as three figures and the numbered selector with each one's set segments (the
/// mockup's head), then the one warning, the engine's sentence as Atlas's line, the missions (each one: vállalom /
/// elengedem, „Miért ez?"), the day's line-up, and the start button always in reach at the bottom. The player itself
/// is unchanged.
struct ZMEdzesBriefing: View {
    let workout: TodayWorkout
    let missions: [TrainMission]
    let dayLine: String?
    /// The missions he has let go of. Owned by the room, so the choice survives this screen closing.
    @Binding var released: Set<UUID>
    /// The workout already runs: the button goes back to the player and the missions are already decided.
    var running: Bool = false
    /// The running session, when there is one: it knows the sets done on the phone before the server does.
    var session: WorkoutSession? = nil
    let onClose: () -> Void
    let onStart: () -> Void

    @State private var why: TrainMission?
    /// The exercise shown in the route head: the one a station on the page asked for, else the next one.
    @State private var picked: Int?

    private var stations: [ZMEdzesStation] { ZMEdzesStations.build(workout, session: session) }

    private var taken: [TrainMission] { missions.filter { !released.contains($0.exerciseId) } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: ZM.gap) {
                topBar
                focus.zmReveal(0)
                if !workout.exercises.isEmpty {
                    route.zmReveal(1)
                    exerciseCard.zmReveal(1)
                }
                if let warning { warningTile(warning).zmReveal(1) }
                if let sentence { atlasTile(sentence).zmReveal(2) }
                if !missions.isEmpty { missionSection.zmReveal(3) }
                lineUp.zmReveal(4)
            }
            .padding(.horizontal, ZM.margin)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .defaultScrollAnchor(ZMEdzesBriefing.debugAnchor)
        .safeAreaInset(edge: .bottom) { startBar }
        .background { ZMGround() }
        .vkScheme()
        .sheet(item: $why) { whySheet($0) }
        .onAppear {
            guard picked == nil else { return }
            let all = stations
            if let id = ZMEdzesFocus.take(), let i = all.firstIndex(where: { $0.id == id }) { picked = i }
            else { picked = ZMEdzesStations.next(all) ?? 0 }
        }
    }

    // MARK: head

    private var topBar: some View {
        HStack(spacing: 12) {
            ZMCoinButton(.close, label: "Vissza", hint: running ? "Vissza a futó edzéshez" : "Bezárja az eligazítást",
                         action: onClose)
            Text("Eligazítás").font(.headline).foregroundStyle(ZM.ink).accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            if let dayLine { ZMChip(dayLine) }
        }
        .padding(.top, 8)
        .padding(.bottom, 4)
    }

    /// The day's own name and what it asks, the expected time and the counts as small figures under it.
    private var focus: some View {
        VStack(spacing: 10) {
            if running { ZMChip("FUT", on: true).accessibilityLabel("Fut az edzés") }
            Text(workout.title ?? "A mai edzés").font(.system(.largeTitle, design: .serif, weight: .medium))
                .foregroundStyle(ZM.ink).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if !lede.isEmpty {
                Text(lede).font(.subheadline).foregroundStyle(ZM.ink2).multilineTextAlignment(.center)
            }
            // one row; two columns at the accessibility sizes
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4, alignment: .top),
                                     count: type.isAccessibilitySize ? 2 : figureCount), spacing: 10) {
                if let minutes = workout.durationEst { time(minutes).frame(maxWidth: .infinity) }
                figure("\(workout.exercises.count)", "gyakorlat")
                figure(workingSets > 0 ? "\(workingSets)" : "–", "éles sorozat")
                if !missions.isEmpty { figure("\(taken.count)", "küldetés") }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
    }

    @Environment(\.dynamicTypeSize) private var type

    private var figureCount: Int { 2 + (workout.durationEst == nil ? 0 : 1) + (missions.isEmpty ? 0 : 1) }

    private func figure(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.title3.weight(.light)).monospacedDigit().foregroundStyle(ZM.ink)
            Text(label).font(.caption).foregroundStyle(ZM.ink2)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(value == "–" ? "\(label): nincs adat" : "\(value) \(label)")
    }

    /// „54–66 perc, a saját tempód alapján" — the plan's estimate ±10 %, as `VKTimeRange` says it.
    private func time(_ minutes: Int) -> some View {
        let low = max(1, Int((Double(minutes) * 0.9).rounded())), high = Int((Double(minutes) * 1.1).rounded())
        return VStack(spacing: 2) {
            Text("\(low)–\(high)").font(.title3.weight(.light)).monospacedDigit().foregroundStyle(ZM.ink)
            Text("perc").font(.caption).foregroundStyle(ZM.ink2)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Várható idő \(low)–\(high) perc, a saját tempód alapján")
    }

    // MARK: the route head

    /// The day's exercises on the Edzés window; a station picks the exercise shown under it.
    private var route: some View {
        ZMWindow(.edzes, height: type.isAccessibilitySize ? 280 : 220, veil: 0.18) { Color.clear }
            .overlay {
                ZMEdzesRouteLayer(stations: stations, selected: picked) { i in
                    withAnimation(ZMMotion.tap) { picked = i }
                }
                .padding(.horizontal, 4).padding(.vertical, 6)
            }
            .sensoryFeedback(.selection, trigger: picked)
            .zmSilentTitle("A mai útvonal")
    }

    /// The picked exercise: its name and place, sets · reps · rest as three figures, then the numbered selector with
    /// every exercise's sets as segments.
    @ViewBuilder private var exerciseCard: some View {
        let all = stations
        let i = min(max(picked ?? 0, 0), max(all.count - 1, 0))
        if all.indices.contains(i), workout.exercises.indices.contains(i) {
            let e = workout.exercises[i], st = all[i]
            ZMTile(.milk, padding: 16) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(vkSentence(SubMuscles.name(e.muscle))).font(.caption.weight(.semibold)).foregroundStyle(ZM.glacier)
                            Text(e.name).font(.system(.title2, design: .serif, weight: .medium)).foregroundStyle(ZM.ink)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 6)
                        HStack(alignment: .firstTextBaseline, spacing: 2) {
                            Text("\(st.number)").font(.title2.weight(.light)).monospacedDigit()
                            Text("/ \(all.count)").font(.subheadline).monospacedDigit().foregroundStyle(ZM.ink2)
                        }
                        .foregroundStyle(ZM.ink).fixedSize()
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(st.number). gyakorlat a \(all.count)-ből: \(e.name), \(vkSentence(SubMuscles.name(e.muscle)))")
                    HStack(spacing: 0) {
                        stat("\(st.sets)", "sorozat")
                        Rectangle().fill(ZM.hairline).frame(width: 1, height: 36)
                        stat(reps(e), "ismétlés")
                        Rectangle().fill(ZM.hairline).frame(width: 1, height: 36)
                        stat("\(rest(e))", "mp pihenő")
                    }
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    selector(all)
                }
            }
        }
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.system(.title, weight: .light)).monospacedDigit().foregroundStyle(ZM.ink)
                .lineLimit(1).minimumScaleFactor(0.7)
            Text(label).font(.caption).foregroundStyle(ZM.ink2)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(value) \(label)")
    }

    /// The working sets' target reps (one number or a range), else the plan's own rep range.
    private func reps(_ e: PlannedExercise) -> String {
        let targets = e.sets.filter { $0.kind == .working }.compactMap(\.targetReps)
        if let lo = targets.min(), let hi = targets.max() { return lo == hi ? "\(lo)" : "\(lo)–\(hi)" }
        return e.repMin == e.repMax ? "\(e.repMin)" : "\(e.repMin)–\(e.repMax)"
    }

    /// The rest the player will count after a working set: the plan's own, else the player's default.
    private func rest(_ e: PlannedExercise) -> Int {
        Int(WorkoutSession.rest(after: e.sets.first { $0.kind == .working }).rounded())
    }

    private func selector(_ all: [ZMEdzesStation]) -> some View {
        let cols = Array(repeating: GridItem(.flexible(), spacing: 8), count: type.isAccessibilitySize ? 3 : min(5, max(all.count, 1)))
        return LazyVGrid(columns: cols, spacing: 8) {
            ForEach(Array(all.enumerated()), id: \.element.id) { i, st in
                let on = i == picked
                Button { withAnimation(ZMMotion.tap) { picked = i } } label: {
                    VStack(spacing: 6) {
                        if st.done {
                            ZMGlyphView(.check, size: 16, weight: 2).foregroundStyle(on ? ZM.onSlate : ZM.glacier)
                        } else {
                            Text("\(st.number)").font(.headline).monospacedDigit().foregroundStyle(on ? ZM.onSlate : ZM.ink)
                        }
                        HStack(spacing: 2) {
                            ForEach(0..<min(st.sets, 8), id: \.self) { k in
                                Capsule().fill(k < st.doneSets ? (on ? ZM.onSlate : ZM.glacier) : (on ? ZM.onSlate.opacity(0.35) : ZM.frost))
                                    .frame(height: 3)
                            }
                        }
                        .padding(.horizontal, 6)
                    }
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(on ? ZM.glacier : ZM.sunk))
                    .contentShape(.rect)
                }
                .buttonStyle(ZMPressStyle())
                .accessibilityLabel("\(st.number). \(st.name)")
                .accessibilityValue(st.done ? "Megvan" : "\(st.doneSets) / \(st.sets) sorozat")
                .accessibilityAddTraits(on ? [.isSelected] : [])
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    /// „5 gyakorlat, 16 éles sorozat. Hát, bicepsz." — counted from the plan, never rounded up.
    /// Only the muscles: the counts are the three coins right under it.
    private var lede: String {
        orderedMuscles.prefix(3).map { $0.capitalizedFirst }.joined(separator: ", ")
    }

    private var workingSets: Int {
        workout.exercises.reduce(0) { sum, e in
            let w = e.sets.filter { $0.kind == .working }.count
            return sum + (w > 0 ? w : e.workingCount)
        }
    }

    private var orderedMuscles: [String] {
        var sets: [String: Int] = [:]
        for e in workout.exercises {
            let w = e.sets.filter { $0.kind == .working }.count
            sets[muscleName(e.muscle), default: 0] += w > 0 ? w : e.workingCount
        }
        return sets.sorted { ($0.value, $1.key) > ($1.value, $0.key) }.map(\.key)
    }

    // MARK: watch out · Atlas's line

    private var warning: (title: String, line: String)? {
        if let c = workout.comeback {
            return ("Kímélő mód · \(c.index) / \(c.total)",
                    "Visszatérés után vagy: a mai terhelés szándékosan könnyebb. Ha jól megy, a következő alkalom már többet kér.")
        }
        if let e = workout.exercises.first(where: { ($0.warning ?? "").isEmpty == false }) {
            return (e.name, e.warning ?? "")
        }
        return nil
    }

    private func warningTile(_ w: (title: String, line: String)) -> some View {
        ZMTile(.milk, padding: 14) {
            HStack(alignment: .top, spacing: 12) {
                ZStack {
                    Circle().fill(ZM.watch.opacity(0.16))
                    ZMGlyphView(.pulse, size: 16, weight: 1.8).foregroundStyle(ZM.watch)
                }
                .frame(width: 34, height: 34)
                VStack(alignment: .leading, spacing: 3) {
                    Text(w.title).font(.subheadline.weight(.semibold)).foregroundStyle(ZM.ink)
                    Text(w.line).font(.footnote).foregroundStyle(ZM.ink2).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// The engine's own sentence about the first mission (or the first exercise's rationale) — never a new one.
    private var sentence: String? {
        taken.first?.why ?? workout.exercises.compactMap { $0.rationale }.first
    }

    private func atlasTile(_ text: String) -> some View {
        ZMTile(.milk, padding: 16) {
            ZMVoice(text).frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Atlas: \(text)")
    }

    // MARK: missions

    private var missionSection: some View {
        VStack(alignment: .leading, spacing: ZM.gap) {
            ForEach(missions) { missionTile($0) }
        }
        .zmSilentTitle("Mit vállalsz ma?")
        .accessibilityHint(running ? "Az edzés már fut, ezek a döntések megvannak — a súlyokat a lejátszóban írod át."
                                   : "Amit elengedsz, a legutóbbi számaival megy — a gyakorlat marad.")
    }

    private func missionTile(_ m: TrainMission) -> some View {
        let isTaken = !released.contains(m.exerciseId)
        let target = targetText(m)
        return ZMTile(isTaken ? .milk : .clear, padding: 14) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 12) {
                    NKRemoteThumb(BoopConfig.mediaURL(m.photo), size: 54)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 3) {
                        ZMLabel(m.kind.hungarian, ink: isTaken ? .accent : .tertiary)
                        Text(m.exerciseName).font(.subheadline.weight(.semibold)).foregroundStyle(ZM.ink).lineLimit(2)
                        if !target.isEmpty {
                            Text(target).font(.system(.title2, weight: .light)).monospacedDigit().foregroundStyle(ZM.ink)
                        }
                        if let from = fromText(m) { Text(from).font(.caption).foregroundStyle(ZM.ink2) }
                    }
                    .accessibilityElement(children: .combine)
                    Spacer(minLength: 0)
                }
                HStack(spacing: 12) {
                    // taken = the lit check (a tap lets it go); let go = the quiet plus (a tap takes it again)
                    ZMRoundButton(isTaken ? .check : .plus, label: isTaken ? "Elengedem: \(m.exerciseName) \(target)" : "Vállalom: \(m.exerciseName) \(target)",
                                  hint: isTaken ? "Most vállalva van; koppintásra elengeded" : "Most el van engedve; koppintásra vállalod",
                                  kind: isTaken ? .prominent : .quiet) {
                        guard !running else { return }
                        if released.contains(m.exerciseId) { released.remove(m.exerciseId) } else { released.insert(m.exerciseId) }
                    }
                    .disabled(running)
                    Button { why = m } label: {
                        Text("?").font(.headline).foregroundStyle(ZM.ink).frame(width: 44, height: 44)
                            .background(Circle().fill(ZM.milk.opacity(0.6)).overlay(Circle().strokeBorder(ZM.frost, lineWidth: 1)))
                            .contentShape(Circle())
                    }
                    .buttonStyle(ZMPressStyle())
                    .accessibilityLabel("Miért ez?")
                    .accessibilityHint("Megmutatja, miért ezt kéri ma az edzésmotor")
                    Spacer(minLength: 0)
                }
            }
        }
        .overlay {
            if !isTaken {
                RoundedRectangle(cornerRadius: ZM.radius, style: .continuous)
                    .strokeBorder(ZM.frost, style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
            }
        }
        .sensoryFeedback(.selection, trigger: isTaken)
    }

    private func targetText(_ m: TrainMission) -> String {
        [m.targetKg.map { nkKg($0) }, m.targetReps.map { "\($0)" }].compactMap { $0 }.joined(separator: " × ")
    }

    private func fromText(_ m: TrainMission) -> String? {
        guard let kg = m.fromKg, let reps = m.fromReps else { return nil }
        return "legutóbb \(nkKg(kg)) × \(reps)"
    }

    // MARK: the line-up

    private var lineUp: some View {
        VStack(alignment: .leading, spacing: ZM.gap) {
            ZMTile(.milk, padding: 8) {
                VStack(spacing: 0) {
                    ForEach(Array(workout.exercises.enumerated()), id: \.element.id) { i, e in
                        if i > 0 { Rectangle().fill(ZM.hairline).frame(height: 1).padding(.leading, 86) }
                        lineUpRow(i + 1, e)
                    }
                }
            }
        }
        .zmSilentTitle("A mai sor")
    }

    private func lineUpRow(_ number: Int, _ e: PlannedExercise) -> some View {
        let mission = missions.contains { $0.exerciseId == e.id && !released.contains($0.exerciseId) }
        return HStack(spacing: 12) {
            Text(String(format: "%02d", number)).font(.footnote.weight(.semibold)).monospacedDigit()
                .foregroundStyle(ZM.ink3).frame(width: 22, alignment: .leading)
            NKRemoteThumb(BoopConfig.mediaURL(e.imageStartURL), size: 44).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(vkSentence(SubMuscles.name(e.muscle))).font(.caption.weight(.semibold)).foregroundStyle(ZM.glacier)
                Text(e.name).font(.subheadline.weight(.medium)).foregroundStyle(ZM.ink).lineLimit(2)
            }
            Spacer(minLength: 0)
            if mission { ZMGlyphView(.target, size: 16, weight: 1.6).foregroundStyle(ZM.glacier) }
        }
        .padding(.horizontal, 8).padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(number). \(vkSentence(SubMuscles.name(e.muscle))), \(e.name)\(mission ? ", küldetés" : "")")
    }

    // MARK: start

    private var startBar: some View {
        Button(action: onStart) {
            ZMGlyphView(.play, size: 26, weight: 2)
                .foregroundStyle(ZM.onSlate)
                .frame(width: 64, height: 64)
                .background(Circle().fill(ZM.glacier))
                .contentShape(Circle())
        }
        .buttonStyle(ZMPressStyle())
        .accessibilityLabel(startLabel)
        .accessibilityHint(running ? "Vissza a lejátszóba" : "Elindítja az edzést")
        .frame(maxWidth: .infinity)
        .padding(.horizontal, ZM.margin)
        .padding(.top, 10)
        .padding(.bottom, 6)
        .background {
            LinearGradient(colors: [ZM.ground2.opacity(0), ZM.ground2.opacity(0.92), ZM.ground2], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea(edges: .bottom)
                .allowsHitTesting(false)
        }
    }

    private var startLabel: String {
        if running { return "Vissza az edzéshez" }
        guard !missions.isEmpty else { return "Indulás" }
        return taken.isEmpty ? "Indulás küldetés nélkül" : "Indulás · \(taken.count) küldetéssel"
    }

    // MARK: why

    private func whySheet(_ m: TrainMission) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        ZMLabel(m.exerciseName)
                        Text(m.kind.hungarian).font(.title2.weight(.semibold)).foregroundStyle(ZM.ink)
                            .accessibilityAddTraits(.isHeader)
                    }
                    Spacer()
                    ZMCoinButton(.close, label: "Bezárás") { why = nil }
                }
                ZMTile(.milk, padding: 16) {
                    Text(m.why).font(.subheadline).foregroundStyle(ZM.ink).lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(20)
        }
        .background { ZMGround() }
        .presentationDetents([.medium, .large])
        .presentationCornerRadius(32)
        .vkScheme()
    }

    /// Simulator review: `-zmScroll 0.5` opens the briefing scrolled too.
    private static var debugAnchor: UnitPoint? {
        #if DEBUG
        let v = UserDefaults.standard.double(forKey: "zmScroll")
        return v > 0 ? UnitPoint(x: 0.5, y: v) : nil
        #else
        return nil
        #endif
    }
}
