import SwiftUI
import BoopCore
import BoopDesign

/// **Eligazítás** in Atlas · Zúzmara (mezo-r36n9.439): the screen between „Indítás" and the first set — the same
/// inputs and acts as `WorkoutBriefing` (the room presents this one when the look is on), on the frost ground: the
/// day's name and what it asks in the slate tile with the time range and the three counts as coins, the one warning,
/// the engine's sentence as Atlas's line, the missions as a list (each one: vállalom / elengedem, „Miért ez?"), the
/// day's line-up, and the start button always in reach at the bottom. The player itself is unchanged.
struct ZMEdzesBriefing: View {
    let workout: TodayWorkout
    let missions: [TrainMission]
    let dayLine: String?
    /// The missions he has let go of. Owned by the room, so the choice survives this screen closing.
    @Binding var released: Set<UUID>
    /// The workout already runs: the button goes back to the player and the missions are already decided.
    var running: Bool = false
    let onClose: () -> Void
    let onStart: () -> Void

    @State private var why: TrainMission?

    private var taken: [TrainMission] { missions.filter { !released.contains($0.exerciseId) } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: ZM.gap) {
                topBar
                focus.zmReveal(0)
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
    }

    // MARK: head

    private var topBar: some View {
        HStack(spacing: 12) {
            ZMCoinButton(.close, label: "Vissza", hint: running ? "Vissza a futó edzéshez" : "Bezárja az eligazítást",
                         action: onClose)
            VStack(alignment: .leading, spacing: 1) {
                Text("ATLAS").font(.caption.weight(.bold)).tracking(4).foregroundStyle(ZM.glacier)
                    .accessibilityHidden(true)
                Text("Eligazítás").font(.headline).foregroundStyle(ZM.ink).accessibilityAddTraits(.isHeader)
            }
            Spacer(minLength: 0)
            if let dayLine { ZMChip(dayLine) }
        }
        .padding(.top, 8)
        .padding(.bottom, 4)
    }

    /// The day's own name and what it asks, the expected time and the three counts.
    private var focus: some View {
        ZMTile(.slate, padding: 18) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 8) {
                    ZMGlyphView(.edzes, size: 18).zmInk(.accent)
                    ZMLabel(running ? "Fut az edzés" : "A mai edzés", ink: .secondary)
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text(workout.title ?? "A mai edzés").font(.system(.largeTitle, weight: .semibold)).zmInk(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    Text(lede).font(.subheadline).zmInk(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                if let minutes = workout.durationEst { time(minutes) }
                HStack(alignment: .top, spacing: 0) {
                    count("\(workout.exercises.count)", "gyakorlat")
                    count(workingSets > 0 ? "\(workingSets)" : "–", "éles sorozat")
                    if !missions.isEmpty { count("\(taken.count)", "küldetés") }
                }
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            }
        }
    }

    private func count(_ value: String, _ label: String) -> some View {
        ZMCoin(value, label: label, size: 62)
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(value == "–" ? "\(label): nincs adat" : "\(value) \(label)")
    }

    /// „54–66 perc, a saját tempód alapján" — the plan's estimate ±10 %, as `VKTimeRange` says it.
    private func time(_ minutes: Int) -> some View {
        let low = max(1, Int((Double(minutes) * 0.9).rounded())), high = Int((Double(minutes) * 1.1).rounded())
        return HStack(alignment: .firstTextBaseline, spacing: 10) {
            ZMNumeral("\(low)–\(high)", unit: "perc", size: 40)
            Text("a saját tempód alapján").font(.footnote).zmInk(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Várható idő \(low)–\(high) perc, a saját tempód alapján")
    }

    /// „5 gyakorlat, 16 éles sorozat. Hát, bicepsz." — counted from the plan, never rounded up.
    private var lede: String {
        let sets = workingSets
        var line = "\(workout.exercises.count) gyakorlat\(sets > 0 ? ", \(sets) éles sorozat" : "")."
        let muscles = orderedMuscles.prefix(3).map { $0.capitalizedFirst }
        if !muscles.isEmpty { line += " " + muscles.joined(separator: ", ") + "." }
        return line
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
            VStack(alignment: .leading, spacing: 8) {
                ZMLabel("Atlas")
                ZMVoice(text)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Atlas: \(text)")
    }

    // MARK: missions

    private var missionSection: some View {
        VStack(alignment: .leading, spacing: ZM.gap) {
            HStack(alignment: .firstTextBaseline) {
                ZMSectionHead("Mit vállalsz ma?")
                Spacer()
                Text("passzolni ér").font(.footnote).foregroundStyle(ZM.ink3).padding(.top, 8)
            }
            ForEach(missions) { missionTile($0) }
            Text(running ? "Az edzés már fut, ezek a döntések megvannak — a súlyokat a lejátszóban írod át."
                         : "Amit elengedsz, a legutóbbi számaival megy — a gyakorlat marad.")
                .font(.footnote).foregroundStyle(ZM.ink3).fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 4)
        }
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
                HStack(spacing: 10) {
                    ZMButton(isTaken ? "Elengedem" : "Vállalom", glyph: isTaken ? nil : .check,
                             kind: isTaken ? .quiet : .primary) {
                        guard !running else { return }
                        if released.contains(m.exerciseId) { released.remove(m.exerciseId) } else { released.insert(m.exerciseId) }
                    }
                    .disabled(running)
                    .accessibilityLabel(isTaken ? "Elengedem: \(m.exerciseName) \(target)" : "Vállalom: \(m.exerciseName) \(target)")
                    ZMButton("Miért ez?", kind: .quiet) { why = m }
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
            HStack(alignment: .firstTextBaseline) {
                ZMSectionHead("A mai sor")
                Spacer()
                if workingSets > 0 { Text("\(workingSets) sorozat").font(.footnote).foregroundStyle(ZM.ink3).padding(.top, 8) }
            }
            ZMTile(.milk, padding: 8) {
                VStack(spacing: 0) {
                    ForEach(Array(workout.exercises.enumerated()), id: \.element.id) { i, e in
                        if i > 0 { Rectangle().fill(ZM.hairline).frame(height: 1).padding(.leading, 86) }
                        lineUpRow(i + 1, e)
                    }
                }
            }
        }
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
            HStack(spacing: 8) {
                ZMGlyphView(.edzes, size: 18, weight: 1.8)
                Text(startLabel).font(.headline).lineLimit(1).minimumScaleFactor(0.8)
            }
            .foregroundStyle(ZM.onSlate)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(Capsule().fill(ZM.glacier))
            .contentShape(Capsule())
        }
        .buttonStyle(ZMPressStyle())
        .accessibilityHint(running ? "Vissza a lejátszóba" : "Elindítja az edzést")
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
                    VStack(alignment: .leading, spacing: 12) {
                        Text(m.why).font(.subheadline).foregroundStyle(ZM.ink).lineSpacing(3)
                            .fixedSize(horizontal: false, vertical: true)
                        Text("Ezt a mondatot az edzésmotor írta, nem Atlas fogalmazta újra.")
                            .font(.footnote).foregroundStyle(ZM.ink3).fixedSize(horizontal: false, vertical: true)
                    }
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
