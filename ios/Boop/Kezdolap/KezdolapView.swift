import SwiftUI
import BoopCore
import BoopDesign

// MARK: - Environment

private struct CloseRoomKey: EnvironmentKey { static let defaultValue: (@MainActor @Sendable () -> Void)? = nil }
extension EnvironmentValues {
    /// The way out of a room the home screen's ring opened: back to the ring, with no navigation pop under it.
    /// nil means the room sits in a navigation stack and closes itself the usual way.
    var closeRoom: (@MainActor @Sendable () -> Void)? {
        get { self[CloseRoomKey.self] }
        set { self[CloseRoomKey.self] = newValue }
    }
}
