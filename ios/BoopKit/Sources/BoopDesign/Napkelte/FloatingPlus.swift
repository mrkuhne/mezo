import SwiftUI

private struct NKFloatingPlusKey: EnvironmentKey { static let defaultValue = false }
public extension EnvironmentValues {
    /// True while the floating „+" hangs over a room page: `NKAreaPage` grows its end spacer so the last row's end
    /// can scroll clear of it.
    var nkFloatingPlus: Bool {
        get { self[NKFloatingPlusKey.self] }
        set { self[NKFloatingPlusKey.self] = newValue }
    }
}
