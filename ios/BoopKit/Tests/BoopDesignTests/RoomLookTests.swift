import SwiftUI
import Testing
@testable import BoopDesign

/// A room may wear its own look (`mezo-r36n9.229`); a room that sets nothing must look as it always did.
struct RoomLookTests {
    @Test func defaultsAreTodaysLook() {
        let look = EnvironmentValues().nkRoomLook
        #expect(look == NKRoomLook())
        #expect(look.card == nil)
        #expect(look.ground == nil)
        #expect(look.accent == nil)
        #expect(look.hot == nil)
        #expect(look.soft == nil)
        #expect(look.naturalPhotos == false)
        #expect(look.landOpacity == 0.28)
        #expect(look.landFades == false)
        #expect(look.headInk == nil)
        #expect(look.headShade == nil)
        #expect(look.proseScales == false)
        #expect(NKCardPhoto(Image(systemName: "chevron.left"), hue: .fuel).scrim)
    }

    @Test func softNeverGoesBelowTheElementsOwn() {
        var look = NKRoomLook()
        #expect(look.softOpacity(0.6, .standard) == 0.6)
        #expect(look.softOpacity(0.6, .increased) == 0.6)
        look.soft = 0.9
        #expect(look.softOpacity(0.6, .standard) == 0.9)
        #expect(look.softOpacity(0.6, .increased) == 1)
        look.soft = 0.8
        #expect(look.softOpacity(0.95, .standard) == 0.95)
    }
}
