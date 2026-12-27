import SwiftUI
import BoopCore
import BoopDesign

/// First run: profile → first weight → Health → the guided setup from its step 4 (life style, goal, tempo, sleep —
/// profile and weight were just asked, `mezo-r36n9.288.29`) → a short Boop hello, then the shell. Leaving the setup
/// early is fine: the hello still comes, and onboarding completes exactly as before.
struct OnboardingFlow: View {
    let me: Me

    /// The first run is in `Porcelan/Indulas` (mezo-r36n9.421.18).

    var body: some View {
        PIndulasDoor(me: me)
    }

}


