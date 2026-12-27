import SwiftUI
import BoopCore
import BoopDesign

// MARK: - Eligazítás — the screen before the first set (B5, owner round 4)

// The owner asked for the Lágy briefing by name on 2026-11-17 („hiányzik az indítás előtti rész"), and named
// what he liked about it: the big title, the time estimate, the mission carousel with the exercise photographs,
// and the day's line-up under it — „csak a mi színvilágunkban".
//
// So this is that screen in Napkelte: the player's own dark ground with one vivid accent, not the bright sunrise
// (the same reasoning as the player — a gym at 7 p.m. is not a sunrise), gold kept for records alone, and every
// number from the server. Two things the Lágy version had are deliberately missing because nothing real stands
// behind them: the per-mission **confidence percentage** (the engine computes nothing of the sort) and the
// „3 küldetés" scoring language of the web app's quests. A mission here is a step the engine actually took.
//
// It is a full-screen cover at page level, outside the area-page system, like the player it leads into.

struct WorkoutBriefing: View {
    let workout: TodayWorkout
    let missions: [TrainMission]
    let hue: Hue
    let dayLine: String?
    /// The missions he has let go of. Owned by the room, so the choice survives this screen closing.
    @Binding var released: Set<UUID>
    /// True when the workout is already running and he is only looking at the day again: the button then
    /// takes him back to the player instead of starting anything, and the missions are already decided.
    var running: Bool = false
    let onClose: () -> Void
    let onStart: () -> Void

    @State var why: TrainMission?

    var taken: [TrainMission] { missions.filter { !released.contains($0.exerciseId) } }

    var body: some View {
        porcelainFace
    }

    // MARK: Head

    var header: some View {
        HStack(spacing: 12) {
            VKCloseButton(symbol: "chevron.down", label: "Vissza", action: onClose)
                .frameProbe("brief.close")
            VStack(spacing: 1) {
                Text("Eligazítás").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                if let dayLine {
                    Text(dayLine).font(.caption).foregroundStyle(VK.ink2).lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity)
            Color.clear.frame(width: 44, height: 44)
        }
        .padding(.horizontal, 14).padding(.top, 8)
    }

    /// „Pull Day." — the day's own name, big. The title is the server's.
    var title: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(workout.title ?? "A mai edzés")
                .font(.largeTitle.weight(.bold)).foregroundStyle(VK.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text(lede).font(.subheadline).foregroundStyle(VK.ink2).lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// „5 gyakorlat, 16 éles sorozat. Hát, bicepsz." — counted from the plan, never rounded up.
    var lede: String {
        var parts: [String] = []
        let sets = workingSets
        parts.append("\(workout.exercises.count) gyakorlat\(sets > 0 ? ", \(sets) éles sorozat" : "")")
        let muscles = orderedMuscles.prefix(3).map { $0.capitalizedFirst }
        var line = parts.joined() + "."
        if !muscles.isEmpty { line += " " + muscles.joined(separator: ", ") + "." }
        return line
    }

    /// The movement the day is about (`TrainScene`).
    var scene: String {
        TrainScene.workout(workout.exercises.map { .init(muscle: $0.muscle, sets: $0.sets.count) }, name: workout.title)
    }

    var workingSets: Int {
        workout.exercises.reduce(0) { sum, e in
            let w = e.sets.filter { $0.kind == .working }.count
            return sum + (w > 0 ? w : e.workingCount)
        }
    }

    /// The muscles today loads, hardest first, grouped by **the name he reads** — the catalog splits a muscle
    /// into parts (`back-wide`, `back-mid`), and „Hát, Hát, Bicepsz" is how that looked on screen.
    var orderedMuscles: [String] {
        var sets: [String: Int] = [:]
        for e in workout.exercises {
            let w = e.sets.filter { $0.kind == .working }.count
            sets[muscleName(e.muscle), default: 0] += w > 0 ? w : e.workingCount
        }
        return sets.sorted { ($0.value, $1.key) > ($1.value, $0.key) }.map(\.key)
    }

    var numbers: some View {
        VKStatRow([
            VKStat(value: "\(workout.exercises.count)", label: "gyakorlat", hot: true),
            VKStat(value: workingSets > 0 ? "\(workingSets)" : nil, label: "éles sorozat"),
            VKStat(value: missions.isEmpty ? nil : "\(taken.count)", label: "küldetés"),
        ], hue: VK.terheles)
    }

    // MARK: Watch out

    /// The one thing worth a warning today: a kímélő-mód comeback, or an exercise the server marked.
    var warning: (title: String, line: String)? {
        if let c = workout.comeback {
            return ("Kímélő mód · \(c.index) / \(c.total)",
                    "Visszatérés után vagy: a mai terhelés szándékosan könnyebb. Ha jól megy, a következő alkalom már többet kér.")
        }
        if let e = workout.exercises.first(where: { ($0.warning ?? "").isEmpty == false }) {
            return (e.name, e.warning ?? "")
        }
        return nil
    }

    // MARK: Missions

    func targetText(_ m: TrainMission) -> String {
        [m.targetKg.map { nkKg($0) }, m.targetReps.map { "\($0)" }]
            .compactMap { $0 }.joined(separator: " × ")
    }

// MARK: Boop

    /// Boop's one line before the first set — **the engine's own sentence about the first mission**, not a new
    /// one written here. With no mission at all there is nothing to say and the card does not appear.
    var sentence: String? {
        taken.first?.why ?? workout.exercises.compactMap { $0.rationale }.first
    }

    var startLabel: String {
        if running { return "Vissza az edzéshez" }
        guard !missions.isEmpty else { return "Indulás" }
        return taken.isEmpty ? "Indulás küldetés nélkül" : "Indulás · \(taken.count) küldetéssel"
    }
}
