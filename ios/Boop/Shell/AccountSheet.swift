import SwiftUI
import BoopCore
import BoopDesign

/// Opens the account sheet from inside a page (Ma's title-row avatar); the sheet itself hangs on the shell.
private struct OpenAccountKey: EnvironmentKey { static let defaultValue: @MainActor @Sendable () -> Void = {} }
extension EnvironmentValues {
    var openAccount: @MainActor @Sendable () -> Void {
        get { self[OpenAccountKey.self] }
        set { self[OpenAccountKey.self] = newValue }
    }
}

/// Who is signed in, sign-out (with its confirmation).
struct AccountSheet: View {
    let me: Me
    @Environment(Session.self) private var session
    @State private var askingSignOut = false
    /// Read here so the sheet's own head follows the switch at once.
    @AppStorage(PCLook.key) private var newLook = false

    var body: some View {
        VKSheetFrame(tone: .ma, eyebrow: "Fiók", title: "A fiókod", scene: "profil") {
            TudasEntryRow()    // Mit tud rólam Boop (mezo-r36n9.319)
            AppearanceCard()   // Kinézet: Sötét · Világos · Rendszer szerint (mezo-r36n9.288.27)
            UjKinezetCard()    // Új kinézet: Atlas · Porcelán, kapcsolóval (mezo-r36n9.421.2)
            EnAccountSection(me: me, asking: $askingSignOut)
        }
        .confirmationDialog("Kijelentkezel?", isPresented: $askingSignOut, titleVisibility: .visible) {
            Button("Kijelentkezem", role: .destructive) { session.signOut() }
            Button("Mégse", role: .cancel) {}
        }
    }
}
