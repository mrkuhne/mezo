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

    @State private var why: TrainMission?

    private var taken: [TrainMission] { missions.filter { !released.contains($0.exerciseId) } }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                // The day's name and what it asks, on the lit head panel (the page's own tone is the training one).
                VStack(alignment: .leading, spacing: 18) {
                    header.padding(.horizontal, -8)
                    HStack(alignment: .bottom, spacing: 8) {
                        title.padding(.bottom, 24)
                        PCHeadFigure(scene, height: 172, maxWidth: 158)
                    }
                }
                .padding(.horizontal, 22).padding(.top, 4)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background { VKHeroPanel(tone: .terheles) }
                VStack(alignment: .leading, spacing: 16) {
                    if let minutes = workout.durationEst { VKTimeRange(minutes: minutes) }
                    numbers
                    if let warning { warningCard(warning) }
                    if !missions.isEmpty { missionSection }
                    lineUp
                    if let sentence { boopCard(sentence) }
                    startButton
                }
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 44)
            }
        }
        .scrollIndicators(.hidden)
        .background(VK.ground.ignoresSafeArea())
        .vkScheme()
        .sheet(item: $why) { mission in
            VKSheetFrame(tone: .terheles, eyebrow: mission.exerciseName, title: mission.kind.hungarian, scene: "rekord") {
                VKGlassCard {
                    VStack(alignment: .leading, spacing: 14) {
                        Text(mission.why).font(.subheadline).foregroundStyle(VK.ink).lineSpacing(3)
                        Text("Ezt a mondatot az edzésmotor írta, nem Boop fogalmazta újra.")
                            .font(.footnote).foregroundStyle(VK.ink3)
                    }
                }
            }
            .vkSheetStyle([.medium])
        }
    }

    // MARK: Head

    private var header: some View {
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
    private var title: some View {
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
    private var lede: String {
        var parts: [String] = []
        let sets = workingSets
        parts.append("\(workout.exercises.count) gyakorlat\(sets > 0 ? ", \(sets) éles sorozat" : "")")
        let muscles = orderedMuscles.prefix(3).map { $0.capitalizedFirst }
        var line = parts.joined() + "."
        if !muscles.isEmpty { line += " " + muscles.joined(separator: ", ") + "." }
        return line
    }

    /// The movement the day is about (`TrainScene`).
    private var scene: String {
        TrainScene.workout(workout.exercises.map { .init(muscle: $0.muscle, sets: $0.sets.count) }, name: workout.title)
    }

    private var workingSets: Int {
        workout.exercises.reduce(0) { sum, e in
            let w = e.sets.filter { $0.kind == .working }.count
            return sum + (w > 0 ? w : e.workingCount)
        }
    }

    /// The muscles today loads, hardest first, grouped by **the name he reads** — the catalog splits a muscle
    /// into parts (`back-wide`, `back-mid`), and „Hát, Hát, Bicepsz" is how that looked on screen.
    private var orderedMuscles: [String] {
        var sets: [String: Int] = [:]
        for e in workout.exercises {
            let w = e.sets.filter { $0.kind == .working }.count
            sets[muscleName(e.muscle), default: 0] += w > 0 ? w : e.workingCount
        }
        return sets.sorted { ($0.value, $1.key) > ($1.value, $0.key) }.map(\.key)
    }

    private var numbers: some View {
        VKStatRow([
            VKStat(value: "\(workout.exercises.count)", label: "gyakorlat", hot: true),
            VKStat(value: workingSets > 0 ? "\(workingSets)" : nil, label: "éles sorozat"),
            VKStat(value: missions.isEmpty ? nil : "\(taken.count)", label: "küldetés"),
        ], hue: VK.terheles)
    }

    // MARK: Watch out

    /// The one thing worth a warning today: a kímélő-mód comeback, or an exercise the server marked.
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

    private func warningCard(_ w: (title: String, line: String)) -> some View {
        VKGlassCard(padding: 14) {
            HStack(alignment: .top, spacing: 11) {
                VKWGlyph("bolt-peach", VK.terheles2, size: 19)
                VStack(alignment: .leading, spacing: 3) {
                    Text(w.title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                    Text(w.line).font(.footnote).foregroundStyle(VK.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Missions

    private var missionSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Mit vállalsz ma?").font(.title3.weight(.bold)).foregroundStyle(VK.ink)
                    .accessibilityAddTraits(.isHeader)
                Text("passzolni ér").font(.footnote).foregroundStyle(VK.ink3)
            }
            .padding(.horizontal, 4)
            NKCarousel(missions, hue: hue, height: 290, widthFraction: 0.74) { m in
                VKMissionCard(kicker: m.kind.hungarian, glyph: m.kind.glyph, exercise: m.exerciseName,
                              target: targetText(m), from: fromText(m),
                              taken: !released.contains(m.exerciseId),
                              photo: { NKRemoteBanner(BoopConfig.mediaURL(m.photo), hue: hue, height: 118) },
                              onWhy: { why = m },
                              onToggle: {
                                  guard !running else { return }
                                  if released.contains(m.exerciseId) { released.remove(m.exerciseId) }
                                  else { released.insert(m.exerciseId) }
                              })
            }
            .frameProbe("brief.carousel")
            Text(running ? "Az edzés már fut, ezek a döntések megvannak — a súlyokat a lejátszóban írod át."
                         : "Amit elengedsz, a legutóbbi számaival megy — a gyakorlat marad.")
                .font(.footnote).foregroundStyle(VK.ink3)
        }
    }

    private func targetText(_ m: TrainMission) -> String {
        [m.targetKg.map { nkKg($0) }, m.targetReps.map { "\($0)" }]
            .compactMap { $0 }.joined(separator: " × ")
    }

    private func fromText(_ m: TrainMission) -> String? {
        guard let kg = m.fromKg, let reps = m.fromReps else { return nil }
        return "legutóbb \(nkKg(kg)) × \(reps)"
    }

    // MARK: The line-up

    private var lineUp: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("A mai sor").font(.title3.weight(.bold)).foregroundStyle(VK.ink)
                    .accessibilityAddTraits(.isHeader)
                if workingSets > 0 {
                    Text("\(workingSets) sorozat").font(.footnote).foregroundStyle(VK.ink3)
                }
            }
            .padding(.horizontal, 4)
            VKGlassCard(padding: 6) {
                VStack(spacing: 0) {
                    ForEach(Array(workout.exercises.enumerated()), id: \.element.id) { i, e in
                        if i > 0 { Rectangle().fill(VK.hairline).frame(height: 1).padding(.leading, 52) }
                        lineUpRow(i + 1, e)
                    }
                }
            }
        }
    }

    private func lineUpRow(_ number: Int, _ e: PlannedExercise) -> some View {
        HStack(spacing: 12) {
            Text(String(format: "%02d", number))
                .font(.footnote.weight(.semibold)).monospacedDigit().foregroundStyle(VK.ink3)
            NKRemoteThumb(BoopConfig.mediaURL(e.imageStartURL), size: 46)
            VStack(alignment: .leading, spacing: 2) {
                Text(vkSentence(SubMuscles.name(e.muscle)))
                    .font(.caption.weight(.semibold)).foregroundStyle(VK.terheles2)
                Text(e.name).font(.subheadline.weight(.medium)).foregroundStyle(VK.ink).lineLimit(2)
            }
            Spacer(minLength: 0)
            if missions.contains(where: { $0.exerciseId == e.id && !released.contains($0.exerciseId) }) {
                VKWGlyph("star-sun", vkGold, size: 15)
            }
        }
        .padding(.horizontal, 10).padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    // MARK: Boop

    /// Boop's one line before the first set — **the engine's own sentence about the first mission**, not a new
    /// one written here. With no mission at all there is nothing to say and the card does not appear.
    private var sentence: String? {
        taken.first?.why ?? workout.exercises.compactMap { $0.rationale }.first
    }

    private func boopCard(_ text: String) -> some View {
        VKGlassCard(padding: 14) {
            HStack(alignment: .top, spacing: 11) {
                VKBoopDot(size: 26)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Boop").font(.footnote.weight(.semibold)).foregroundStyle(VK.ink2)
                    Text(text).font(.subheadline).foregroundStyle(VK.ink).lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var startButton: some View {
        VKButton(startLabel, icon: "bolt.fill", height: 58, action: onStart)
            .padding(.top, 4)
            .frameProbe("brief.start")
    }

    private var startLabel: String {
        if running { return "Vissza az edzéshez" }
        guard !missions.isEmpty else { return "Indulás" }
        return taken.isEmpty ? "Indulás küldetés nélkül" : "Indulás · \(taken.count) küldetéssel"
    }
}
