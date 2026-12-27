import SwiftUI
import BoopCore
import BoopDesign

/// First run: profile → first weight → Health → the guided setup from its step 4 (life style, goal, tempo, sleep —
/// profile and weight were just asked, `mezo-r36n9.288.29`) → a short Boop hello, then the shell. Leaving the setup
/// early is fine: the hello still comes, and onboarding completes exactly as before.
struct OnboardingFlow: View {
    let me: Me
    @Environment(Session.self) private var session
    @Environment(HealthLink.self) private var link: HealthLink?
    @Environment(TestadatokStore.self) private var testadatok: TestadatokStore?
    @Environment(SulyStore.self) private var suly: SulyStore?
    @State private var model: OnboardingModel?
    @State private var hello = HelloGate()
    @Environment(RutinHub.self) private var rutin: RutinHub?
    @Environment(\.planClient) private var plan

    /// The sex he has just chosen, until the saved profile is read back: the next steps' pictures follow it.
    @State private var pickedSex: String?
    @Environment(\.pcFigureSex) private var profileSex

    /// „Új kinézet": the new first run (`Porcelan/Indulas`, mezo-r36n9.421.18). Off = today's flow, untouched.

    var body: some View {
        PIndulasDoor(me: me)
    }

}

/// Opens once the hello shows: after the connect flow, or straight away when already connected.
@MainActor @Observable private final class HelloGate { var connecting = false; var setup = false; var showing = false }

