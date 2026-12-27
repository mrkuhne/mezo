import Testing
import BoopDesign
@testable import Boop

/// Where the Porcelán shell shows a room a page asks for (Zárás Z1, `mezo-r36n9.421.76`). A habit that a finished
/// workout fulfils asks for the training room: that is the Edzés tab, never the old four-tab page pushed over Ma.
struct PorcelanRoomRouteTests {
    @Test func theTrainingRoomIsTheEdzesTab() {
        #expect(PorcelanRoomRoute.target(RoomEntry(.mozgas)) == .tab(.edzes))
        // a sub-target does not bring the old page back either
        #expect(PorcelanRoomRoute.target(RoomEntry(.mozgas, sub: "mezo")) == .tab(.edzes))
        #expect(PorcelanRoomRoute.target(RoomEntry(.mozgas, tab: "ma")) == .tab(.edzes))
    }

    @Test func thePlainFoodRoomIsTheEtelTab() {
        #expect(PorcelanRoomRoute.target(RoomEntry(.fuel)) == .tab(.etel))
        #expect(PorcelanRoomRoute.target(RoomEntry(.fuel, sub: "menu")) == .push)
        #expect(PorcelanRoomRoute.target(RoomEntry(.fuel, tab: "kamra")) == .push)
    }

    @Test func everyOtherRoomIsPushedOverThePage() {
        #expect(PorcelanRoomRoute.target(RoomEntry(.alvas)) == .push)
        #expect(PorcelanRoomRoute.target(RoomEntry(.suly)) == .push)
    }
}
