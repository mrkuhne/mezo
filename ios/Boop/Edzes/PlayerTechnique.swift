import SwiftUI
import BoopCore
import BoopDesign

// MARK: - The technique and the challenge in the player (mezo-r36n9.84)

// The pieces the active workout adds for an intensity technique (spec 2026-11-17 §6.10, the round-7 simulator spike
// on `spike/boop-blokk-epito`, dressed in the player's dark look):
//
//   • the exercise head says up front what is special about it today — a technique pill, a „KIHÍVÁS" pill;
//   • when the technique set is current, a **step card** says what to do, one line per step („1 · bukásig",
//     „2 · 30 mp pihenő", „3 · 42,5 kg, ugyanannyi"), the current one lit, the short rest counting down in it;
//   • the half reps are **their own moment** after the last full set: a counter, the number to beat, done.
//
// The marks and the challenge's yellow are the block builder's own (`PlanMark`, `planWarn`), so a technique looks the
// same where it is set and where it is lifted. Gold stays the record's: a beaten half-rep best is a record.

/// The mark of a technique, the same as in the builder.
func techniqueMark(_ t: SetTechnique) -> PlanMark.Kind {
    switch t {
    case .none: .keep
    case .restDrop: .timer
    case .drop: .drop
    case .myo, .restPause: .myo
    case .partials: .partials
    case .topPause: .timer
    }
}

/// What the step card says, line by line, for one technique set. Built from the server's own prescription, so a
/// different drop percent or rest in the config reads right without a client change.
enum TechniqueLines {
    /// The lines, and which one is current. `run` is nil before the main part is done.
    static func lines(plan: PrescribedSet, run: TechniqueRun?) -> (lines: [String], current: Int) {
        guard let technique = plan.technique else { return ([], 0) }
        var lines = [mainLine(plan)]
        var current = 0
        switch technique {
        case .myo, .restPause:
            // Four identical mini-sets would be eight lines; they read as one rest and one repeating step.
            let minis = plan.legs.filter { $0.kind == .mini }
            guard let mini = minis.first else { break }
            if mini.restBeforeSec > 0 { lines.append("\(mini.restBeforeSec) mp pihenő") }
            let range = mini.minReps.map { "\($0)–\(mini.reps ?? $0)" } ?? "\(mini.reps ?? 4)"
            let done = run.map { $0.legs.filter { $0.kind == .mini }.count } ?? 0
            lines.append("\(range) ismétlés · \(min(done + 1, minis.count)). / \(minis.count) mini szett")
            // The challenge after the myo set (owner 2026-11-19: a technique and the challenge on one exercise).
            if plan.legs.last?.kind == .partials { lines.append(legLine(plan.legs.last!, main: nil)) }
            if let run {
                let resting = run.restEndsAt.map { $0 > Date() } ?? false
                if run.next?.kind == .partials { current = lines.count - 1 }
                else { current = mini.restBeforeSec > 0 ? (resting ? 1 : 2) : 1 }
            }
        default:
            var stepIndex: [Int] = []          // the line each leg's own step sits on
            var restIndex: [Int] = []
            for leg in plan.legs {
                if leg.restBeforeSec > 0 { restIndex.append(lines.count); lines.append("\(leg.restBeforeSec) mp pihenő") }
                else { restIndex.append(-1) }
                stepIndex.append(lines.count)
                lines.append(legLine(leg, main: run?.main))
            }
            if let run, plan.legs.indices.contains(run.at) {
                let i = run.at
                let resting = run.restEndsAt.map { $0 > Date() } ?? false
                current = resting && restIndex[i] >= 0 ? restIndex[i] : stepIndex[i]
            }
        }
        return (lines, current)
    }

    static func mainLine(_ plan: PrescribedSet) -> String {
        if plan.technique == .partials { return "Az utolsó teljes sorozat" }
        switch plan.targetRIR {
        case 0?: return "Bukásig"
        case let r?: return "Majdnem bukásig · \(r) tartalék"
        case nil: return "Bukásig"
        }
    }

    static func legLine(_ leg: PrescribedLeg, main: SessionSet?) -> String {
        switch leg.kind {
        case .drop:
            let kg = main.map { WorkoutSession.legDefaults(leg, main: $0, plannedKg: nil).kg } ?? leg.weightKg
            let weight = kg.map { nkKg($0) } ?? "\(leg.dropPercent ?? 30)%-kal kevesebb súly"
            return leg.toFailure ? "\(weight), újra bukásig" : "\(weight), ugyanannyi"
        case .mini:
            return "\(leg.reps ?? 4) ismétlés"
        case .partials:
            return "Kihívás: félismétlések, amennyi megy"
        }
    }

    /// The one line under a set row that says what the technique adds — planned or done.
    static func rowNote(plan: PrescribedSet?, logged: SessionSet?) -> String? {
        if let logged, let t = logged.technique {
            if t == .topPause { return t.name }
            let legs = logged.legs ?? []
            if t == .partials { return "+ \(logged.partials ?? 0) félismétlés" }
            let steps = legs.filter { $0.kind != .partials }
            let half = logged.partials.map { " · + \($0) félismétlés" } ?? ""
            if steps.isEmpty { return "\(t.name.lowercased()) · megállt a főrész után\(half)" }
            let parts = steps.map { leg in
                [leg.weightKg.map { WorkoutPlayer.plain($0) }, leg.reps.map { "\($0)" }]
                    .compactMap { $0 }.joined(separator: " × ")
            }
            return "\(t.name.lowercased()) · \(parts.joined(separator: " · "))\(half)"
        }
        guard let plan, (plan.isTechnique || plan.technique == .topPause), let t = plan.technique else { return nil }
        if t == .topPause { return t.name }
        if t == .partials { return "utána félismétlések, amennyi megy" }
        let then = plan.legs.last?.kind == .partials ? ", utána a kihívás" : ""
        return "\(t.name.lowercased()) az utolsó sorozaton\(then)"
    }
}

/// „PIHENŐS DROP" in the head, with its mark.
/// Under the exercise's name: today's challenge and special last set, said in a sentence (mezo-r36n9.195). The
/// challenge wears its flag and yellow, a technique alone its own mark in the page's glow.
struct TechniqueHeadlineRow: View {
    let text: String
    let challenge: Bool
    let technique: SetTechnique?
    let hue: Hue
    var body: some View {
        let tint = challenge ? planWarn : VK.terheles
        HStack(alignment: .firstTextBaseline, spacing: 7) {
            PlanMark(challenge ? .flag : techniqueMark(technique ?? .none), color: tint, size: 13)
            Text(text).font(.subheadline.weight(.semibold)).foregroundStyle(tint)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Ma: \(text)")
    }
}

/// The dim line on a day that leaves the plan out: what the mesocycle has on this exercise, and why it is off today.
struct TechniqueSkippedRow: View {
    let text: String
    let challenge: Bool
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 7) {
            PlanMark(challenge ? .flag : .keep, color: .white.opacity(0.5), size: 12)
            Text(text).font(.footnote).foregroundStyle(VK.ink2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
    }
}

/// The step card: what the technique set asks for, step by step, the current one lit and the rest counting down in
/// it. Before the main part is done every line is still ahead, the first one lit.
struct TechniqueStepCard: View {
    let technique: SetTechnique
    let lines: [String]
    let current: Int
    /// The short rest inside the set, when it is running.
    let remaining: TimeInterval?
    let total: TimeInterval?
    let hue: Hue

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                PlanMark(techniqueMark(technique), color: VK.terheles, size: 17)
                Text("\(technique.name) · ez az utolsó sorozat")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(VK.terheles)
                    .lineLimit(1).minimumScaleFactor(0.8)
            }
            ForEach(Array(lines.enumerated()), id: \.offset) { i, text in
                HStack(spacing: 12) {
                    ZStack {
                        Circle().fill(i < current ? AnyShapeStyle(VK.better)
                                      : (i == current ? AnyShapeStyle(VK.terheles) : AnyShapeStyle(.white.opacity(0.1))))
                            .frame(width: 26, height: 26)
                        if i < current {
                            PlanMark(.check, color: VK.ground, size: 13)
                        } else {
                            Text("\(i + 1)").font(.footnote.weight(.bold))
                                .foregroundStyle(i == current ? VK.ground : .white.opacity(0.6))
                        }
                    }
                    Text(text).font(.subheadline.weight(i == current ? .semibold : .regular))
                        .foregroundStyle(.white.opacity(i == current ? 1 : (i < current ? 0.5 : 0.6)))
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    if i == current, let remaining {
                        Text(clock(remaining)).font(.title3.weight(.semibold))
                            .foregroundStyle(VK.terheles)
                            .contentTransition(.numericText(countsDown: true))
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityValue(i < current ? "kész" : (i == current ? "most" : "hátra"))
            }
            if let remaining, let total, total > 0 {
                VKTickBar(fraction: min(1, remaining / total), hue: VK.terheles).frame(height: 24)   // owner 2026-12-08:
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(VK.terheles.opacity(0.1)))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(VK.terheles.opacity(0.35), lineWidth: 1))
    }

    private func clock(_ t: TimeInterval) -> String {
        let s = Int(max(0, t.rounded()))
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}

/// The half reps: one big ring he taps for every rep, the number to beat beside it. With no best yet it simply
/// counts — the app does not invent a number for him to chase.
struct PartialsCounter: View {
    @Binding var count: Int
    let best: Int?
    let challenge: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var beaten: Bool { best.map { count > $0 } ?? false }
    private var accent: Color { challenge ? planWarn : .white }

    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 8) {
                PlanMark(challenge ? .flag : .partials, color: accent, size: 18)
                Text(challenge ? "Kihívás · azonnal, pihenő nélkül" : "Félismétlések · azonnal")
                    .font(.caption2.weight(.semibold)).foregroundStyle(accent)
            }
            Text("Félismétlések, amennyi megy").font(.title2.weight(.bold)).foregroundStyle(VK.ink)
                .multilineTextAlignment(.center)
            Text("Csak az alsó, nyújtott fele a mozgásnak. Számold, és állj meg, amikor már nem megy tisztán.")
                .font(.subheadline).foregroundStyle(VK.ink2).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            // A wheel, not a ring and ± (owner 2026-12-08) — drag up for more, faint numbers above and below,
            // a tick on every step.
            PartialsWheel(count: $count, accent: beaten ? vkGold : VK.ink)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Félismétlések: \(count). \(caption)")
                .accessibilityAdjustableAction { dir in
                    switch dir {
                    case .increment: count += 1
                    case .decrement: count = max(0, count - 1)
                    @unknown default: break
                    }
                }
            Text(caption).font(.footnote.weight(.semibold)).foregroundStyle(beaten ? vkGold : .white.opacity(0.55))
            Text("görgesd felfelé minden ismétlésnél").font(.caption).foregroundStyle(VK.ink3)
        }
        .padding(.top, 4)
        .sensoryFeedback(.selection, trigger: count)
    }

    private var caption: String {
        if beaten { return "új csúcs" }
        if let best { return "a csúcsod \(best)" }
        return "még nincs csúcsod"
    }
}


/// A vertical wheel for the half reps (owner 2026-12-08) — the count big in the middle, two faint steps above (fewer) and below
/// (more); dragging up brings the higher numbers in, a tap on a faint one takes it.
struct PartialsWheel: View {
    @Binding var count: Int
    let accent: Color
    @State private var dragStart: Int?
    private let rowHeight: CGFloat = 46

    var body: some View {
        VStack(spacing: 0) {
            faint(count - 2, far: true)
            faint(count - 1, far: false)
            // Only the middle band drags (it keeps tracking once started), so a scroll that starts on the faint rows
            // still moves the page on a small phone.
            Text("\(count)").font(.system(size: 72, weight: .semibold, design: .rounded)).monospacedDigit()
                .foregroundStyle(accent).contentTransition(.numericText()).frame(height: 88)
                .frame(maxWidth: .infinity).contentShape(Rectangle())
                .highPriorityGesture(DragGesture(minimumDistance: 3).onChanged { g in
                    let start = dragStart ?? count
                    if dragStart == nil { dragStart = start }
                    count = Self.count(start: start, dragHeight: g.translation.height, rowHeight: rowHeight)
                }.onEnded { _ in dragStart = nil })
            faint(count + 1, far: false)
            faint(count + 2, far: true)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .background {
            ZStack {
                KajaGlass(radius: 28)
                RoundedRectangle(cornerRadius: 20, style: .continuous).fill(.white.opacity(0.06))
                    .frame(height: 92).padding(.horizontal, 40)
            }
        }
        .mask(LinearGradient(stops: [.init(color: .black.opacity(0.35), location: 0), .init(color: .black, location: 0.3),
                                     .init(color: .black, location: 0.7), .init(color: .black.opacity(0.35), location: 1)],
                             startPoint: .top, endPoint: .bottom))
    }

    /// Drag up (negative height) for more, one step per row, never below 0.
    nonisolated static func count(start: Int, dragHeight: CGFloat, rowHeight: CGFloat) -> Int {
        max(0, start - Int((dragHeight / rowHeight).rounded()))
    }

    @ViewBuilder private func faint(_ v: Int, far: Bool) -> some View {
        Button { if v >= 0 { count = v } } label: {
            Text(v >= 0 ? "\(v)" : " ").font(.system(size: far ? 22 : 30, weight: .semibold, design: .rounded)).monospacedDigit()
                .foregroundStyle(.white.opacity(far ? 0.14 : 0.30))
                .frame(maxWidth: .infinity).frame(height: rowHeight).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(v < 0)
    }
}
