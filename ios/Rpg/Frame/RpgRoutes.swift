import SwiftUI
import RpgCore
import RpgDesign

/// Where the home screen sends you (`mezo-r36n9.196`): the Nap room on one of its tabs, an area's room, or Boop's chat.
enum KezdolapRoute: Equatable {
    /// The Nap room (decision #135): Ma (the day page) or Napok (the last 14 days).
    case nap(NapTab)
    /// An area's room, on the tab it asks for (nil = its own default).
    case room(RoomEntry)
    /// Boop's chat — the ring's centre orb (decision #134).
    case chat
    /// RPG app (#182): the „… a Boop appban van.” line.
    case inBoop(String)

    /// The route a destination asks for; `.home` asks for none.
    init?(_ d: BoopDestination) {
        switch d {
        case .home: return nil
        case .nap(let t): self = .nap(t)
        case .room(let e): self = .room(e)
        case .chat: self = .chat
        case .inBoop(let what): self = .inBoop(what)
        }
    }
}

private struct CloseRoomKey: EnvironmentKey { static let defaultValue: (@MainActor @Sendable () -> Void)? = nil }
extension EnvironmentValues {
    /// The way out of a room the home screen's ring opened: back to the ring, with no navigation pop under it.
    /// nil means the room sits in a navigation stack and closes itself the usual way.
    var closeRoom: (@MainActor @Sendable () -> Void)? {
        get { self[CloseRoomKey.self] }
        set { self[CloseRoomKey.self] = newValue }
    }
}
