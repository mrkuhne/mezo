import SwiftUI
import BoopCore
import BoopDesign

/// Sign-in, with a way to register with an invite code.
struct AuthFlow: View {
    @State private var registering = UserDefaults.standard.bool(forKey: "register")
    /// „Új kinézet": the new welcome, registration and sign-in (`Porcelan/Indulas`, mezo-r36n9.421.18). Off = today's.
    var body: some View {
        PAuthFlow()
    }
}

