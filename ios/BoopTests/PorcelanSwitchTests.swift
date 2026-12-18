import Foundation
import Testing
import BoopDesign
@testable import Boop

/// The „Új kinézet" switch (owner 2026-12-18, #264): off is the shipping app exactly. These pin the three doors the
/// new look's pictures come through; the look is passed in, so no test flips the app-wide value under another one.
struct PorcelanSwitchTests {
    @Test func nothingStoredMeansTheShippingLook() throws {
        let name = "porcelan-switch-\(UUID().uuidString)"
        let fresh = try #require(UserDefaults(suiteName: name))
        defer { fresh.removePersistentDomain(forName: name) }
        #expect(PCLook.read(fresh) == false)
        fresh.set(true, forKey: PCLook.key)
        #expect(PCLook.read(fresh))
    }

    @Test func theClayIconsShowOnlyWithTheNewLook() {
        // on: the app's catalog has the picture; off: the drawn symbol stays, whatever the catalog holds
        #expect(PCIconSet.name("drop.fill", look: true) == "pc-ico-drop")
        #expect(PCIconSet.name("drop.fill", look: false) == nil)
        // a control never has a picture, in either look
        #expect(PCIconSet.name("chevron.right", look: true) == nil)
    }

    @Test func theCharacterShowsOnlyWithTheNewLook() {
        #expect(PCFigure.name("merleg", sex: "M", look: true) == "pc-fig-merleg-m")
        #expect(PCFigure.name("merleg", sex: "F", look: true) == "pc-fig-merleg-f")
        #expect(PCFigure.name("merleg", sex: "M", look: false) == nil)
        #expect(PCFigure.name("merleg", sex: "F", look: false) == nil)
    }

    @Test func anOldFrameGetsItsSceneOnlyWithTheNewLook() {
        #expect(PCLook.scene("viz", look: true) == "viz")
        #expect(PCLook.scene("viz", look: false) == nil)
        #expect(PCLook.scene(nil, look: true) == nil)
    }
}
