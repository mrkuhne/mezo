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
