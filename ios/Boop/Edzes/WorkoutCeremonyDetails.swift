import SwiftUI
import BoopCore
import BoopDesign

/// The second step of the workout close (spec §4.2, mezo-r36n9.240.7): recap, kcal, muscles, note, ways out. A section
/// with nothing to say is left out.
struct WorkoutCeremonyDetails: View {
    let facts: WorkoutCeremonyFacts
    /// The frozen session and its close: the gym block is built from them at once (Aznapi mozgás S2).
    let session: WorkoutSession
    let closedAt: Date
    /// From the server, and it may come while the page is open; until then there is no kcal, never a guess.
    let energy: WorkoutEnergy?
    /// The note's moment is the close: none in review.
    let notes: ClosingNotes?
    let review: Bool
    let safeTop: CGFloat
    /// The new look shows the whole closing on this one page, so the ceremony's pass runs here (`PZarasPage`).
    var pass: CeremonyPass? = nil
    var onSkip: () -> Void = {}
    let onNote: () -> Void, onBack: () -> Void, onDone: () -> Void

    @Environment(\.dynamicTypeSize) var type
    @Environment(\.pcFigureSex) var figureSex
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @AccessibilityFocusState var recapFocused: Bool
    @Environment(\.trainClient) var train
    @Environment(\.serverCache) var cache
    /// The day's movement read: once it holds this session's block, the block swaps in with comparison and effort.
    @State var movement: NapiMozgasStore?

    var day: DayMovement? {
        #if DEBUG
        if let sample = PZaras.sampleDay(session, closedAt: closedAt) { return sample }
        #endif
        if case .loaded(let d, _) = movement?.state { return d }
        return nil
    }

    var localID: String { "gym:\(session.ref.uuidString)" }

    var block: MovementBlock {
        Self.pick(local: .gym(session: session, energy: energy, closedAt: closedAt), day: day,
                  sessionStart: session.startedAt)
    }
    let hue = Hue.mozgas

    var body: some View {
        Group { porcelainFace }
        // The day read re-runs when the server's kcal arrives (the finish has landed), and once more a little later.
        .task(id: energy) {
            if movement == nil {
                movement = NapiMozgasStore(date: EdzesFulBuild.ymd(closedAt), train: train, cache: cache)
            }
            await movement?.load()
            try? await Task.sleep(for: .seconds(6))
            if !Task.isCancelled { await movement?.load() }
        }
        .task {
            // Once, after the step has changed: VoiceOver can't be pointed at a page that is still arriving.
            try? await Task.sleep(for: .seconds(0.6))
            if !Task.isCancelled { recapFocused = true }
            // This is the cover's first page: the first try can come before the cover is up.
            try? await Task.sleep(for: .seconds(0.8))
            if !Task.isCancelled, !recapFocused { recapFocused = true }
        }
    }

    /// This session's block from the day answer — a gym block starting within two minutes of the session — or the
    /// local one. The close's own stars stay when the server has none yet.
    static func pick(local: MovementBlock, day: DayMovement?, sessionStart: Date) -> MovementBlock {
        guard let server = day?.blocks.first(where: {
            $0.kind == .gym && abs(($0.startAt ?? .distantPast).timeIntervalSince(sessionStart)) <= 120
        }) else { return local }
        var out = server
        if out.stars == nil { out.stars = local.stars; out.verdict = local.verdict }
        if out.volumeKg == nil { out.volumeKg = local.volumeKg }
        return out
    }

    /// The short day summary replaces the muscle card only once the day answer exists, so nothing is lost offline.
    static func showsSummary(_ day: DayMovement?) -> Bool { !(day?.blocks.isEmpty ?? true) }

}
