import Foundation
import Testing
import BoopDesign
@testable import Boop

/// The „Új kinézet" switch (owner 2026-12-18, #264): off is the shipping app exactly. These pin the three doors the
/// new look's pictures come through; the look is passed in, so no test flips the app-wide value under another one.
struct PorcelanSwitchTests {
    /// What is really stored under a key. The test host runs with `-porcelan NO` (the scheme's test arguments keep the
    /// old screens' tests on the old look), and a launch argument answers `bool(forKey:)` for every suite.
    private func stored(_ name: String, _ key: String = PCLook.key) -> Bool? {
        UserDefaults.standard.persistentDomain(forName: name)?[key] as? Bool
    }
    private func scratch() throws -> (UserDefaults, String) {
        let name = "porcelan-switch-\(UUID().uuidString)"
        return (try #require(UserDefaults(suiteName: name)), name)
    }

    @Test func nothingIsStoredUntilSomethingWritesIt() throws {
        let (fresh, name) = try scratch()
        defer { fresh.removePersistentDomain(forName: name) }
        #expect(stored(name) == nil)
        fresh.set(true, forKey: PCLook.key)
        #expect(stored(name) == true)
    }

    // Zárás Z6: the new look is the default, once per install; the row still switches back and that sticks.
    @Test func aCleanInstallOpensInTheNewLook() throws {
        let (fresh, name) = try scratch()
        defer { fresh.removePersistentDomain(forName: name) }
        PCLook.adoptDefault(fresh)
        #expect(stored(name) == true)
        #expect(stored(name, PCLook.adoptedKey) == true)
    }

    @Test func anOldStoredOffIsTurnedOnOnce() throws {
        let (old, name) = try scratch()
        defer { old.removePersistentDomain(forName: name) }
        old.set(false, forKey: PCLook.key)   // he tried the new look before the Zárás and switched back
        PCLook.adoptDefault(old)
        #expect(stored(name) == true)
    }

    @Test func aSwitchOffAfterTheDefaultSticks() throws {
        let (d, name) = try scratch()
        defer { d.removePersistentDomain(forName: name) }
        PCLook.adoptDefault(d)
        d.set(false, forKey: PCLook.key)     // the row in Settings
        PCLook.adoptDefault(d)               // the next launch
        #expect(stored(name) == false)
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
