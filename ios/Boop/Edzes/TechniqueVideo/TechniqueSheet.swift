import SwiftUI
import BoopCore
import BoopDesign

/// The Technika sheet (spec 2026-11-30 §5.3–§5.7, look §7.1): the technique video — our own card until a tap, then the
/// player — its actions, the stills and the note. One sheet for the player and for the block's exercise settings.
struct TechniqueSheet: View {
    let hue: Hue
    /// Live rest end, read every second; nil in the block (no rest line).
    let restEnds: (@MainActor () -> Date?)?
    let onBack: (() -> Void)?
    /// DEBUG review only: puts the sheet into a state before it is seen.
    let preset: (@MainActor (TechniqueSheetState) async -> Void)?
    @State var state: TechniqueSheetState
    /// The rest clock lives in its own object: only the rest line redraws each second, not the whole sheet.
    @State var restClock = TechniqueRestClock()

    @Environment(\.openURL) var openURL
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @Environment(\.techniquePlayer) var player
    @Environment(\.dynamicTypeSize) var dynamicTypeSize
    @Environment(\.dismiss) var dismissSheet

    init(target: TechniqueTarget, videos: TechniqueVideoModel, hue: Hue,
         restEnds: (@MainActor () -> Date?)?, onBack: (() -> Void)?,
         preset: (@MainActor (TechniqueSheetState) async -> Void)? = nil) {
        self.hue = hue; self.restEnds = restEnds; self.onBack = onBack; self.preset = preset
        _state = State(initialValue: TechniqueSheetState(target: target, videos: videos))
    }

    var body: some View {
        Group {
            // Átépítés 17: the Porcelán face (`Porcelan/EdzesAloldalak/PTechniqueSheet.swift`), the same state.
            porcelainFace.environment(\.pcSkin, .edzes)
        }
        .task {
            if state.target.catalogId != nil { await state.videos.loadCatalog() }
            if let preset { await preset(state) }
        }
        .task(id: restEnds == nil) {
            // The rest end is read live every second, so a skip or +15 s on the Lock Screen shows at once.
            guard let restEnds else { return }
            while !Task.isCancelled {
                restClock.tick(ends: restEnds(), now: Date())
                try? await Task.sleep(for: .seconds(1))
            }
        }
        .onDisappear { state.stop() }
    }

    func animate(_ change: () -> Void) { withAnimation(reduceMotion ? nil : .snappy(duration: 0.25), change) }

    // MARK: The video and its actions

    func stageHeight(_ link: TechniqueVideoLink) -> CGFloat {
        if link.provider == .instagram { return state.instaHeight }
        return link.kind == .shorts ? 520 : 210
    }

}

enum TechniqueSheetTiming {
    /// „Lassan töltődik" after this long; the DEBUG review shortens it.
    nonisolated(unsafe) static var slowAfter: Double = 10
}
