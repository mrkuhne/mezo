import BoopDesign

/// Where the Porcelán shell shows a room that one of its pages asks for (`PorcelanShell.openRoom`). The food and the
/// training room are main pages here, so asking for them selects their tab; every other room is pushed over the page.
/// Zárás Z1 (`mezo-r36n9.421.76`): a habit a finished workout fulfils used to push the old four-tab Edzés page.
enum PorcelanRoomRoute {
    enum Target: Equatable {
        case tab(PCTab)
        case push
    }

    static func target(_ e: RoomEntry) -> Target {
        switch e.hue {
        case .mozgas: .tab(.edzes)
        case .fuel where e.sub == nil && e.tab == nil: .tab(.etel)
        default: .push
        }
    }
}
