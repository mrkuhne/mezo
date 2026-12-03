import SwiftUI
import RpgCore
import RpgDesign

/// Opens the account sheet from inside a page (Ma's title-row avatar); the sheet itself hangs on the shell.
private struct OpenAccountKey: EnvironmentKey { static let defaultValue: @MainActor @Sendable () -> Void = {} }
extension EnvironmentValues {
    var openAccount: @MainActor @Sendable () -> Void {
        get { self[OpenAccountKey.self] }
        set { self[OpenAccountKey.self] = newValue }
    }
}

/// The RPG app's settings: the valley's city, the notifications' main switch, and who is signed in.
struct AccountSheet: View {
    let me: Me
    @Environment(Session.self) private var session
    @State private var askingSignOut = false

    var body: some View {
        NKSheetFrame(hue: .forma, eyebrow: "Beállítások", title: "Beállítások") {
            CityField()
            NotificationSwitchRow()
            EnAccountSection(me: me, asking: $askingSignOut)
        }
        .confirmationDialog("Kijelentkezel?", isPresented: $askingSignOut, titleVisibility: .visible) {
            Button("Kijelentkezem", role: .destructive) { session.signOut() }
            Button("Mégse", role: .cancel) {}
        }
    }
}
