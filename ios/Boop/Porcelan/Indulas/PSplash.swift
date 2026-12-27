import SwiftUI
import BoopCore
import BoopDesign

/// The moment before the session is known, in Atlas · Porcelán (Zárás Z3, `mezo-r36n9.421.76`): the ground and the
/// Atlas mark, nothing to read and nothing to tap.
struct PSplash: View {
    var body: some View {
        ZStack {
            PCGround(lean: .pale).ignoresSafeArea()
            PCAtlasMark(size: 72)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Atlas")
    }
}

/// Signed in, but the server does not answer: the same words and the same one action as the old page.
struct POffline: View {
    @Environment(Session.self) private var session
    @State private var busy = false
    var body: some View {
        PCStepPage("Nem érem el a szervert.", why: "A belépésed megvan, csak most nem jön válasz. Nézd meg a netet, és próbáld újra.",
                   scene: "nincsnet") {
            EmptyView()
        } foot: {
            PCStepFoot("Újra próbálom", busy: busy) {
                guard !busy else { return }
                busy = true
                Task { await session.retry(); busy = false }
            }
        }
    }
}
