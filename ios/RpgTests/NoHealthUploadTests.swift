import Foundation
import Testing
@testable import Rpg

/// The RPG app uploads no Health or calendar data (spec §5.6, mezo-r36n9.249): Boop stays the only uploader.
@MainActor
struct NoHealthUploadTests {
    @Test func theHealthLinkNeverUploads() {
        #expect(HealthLink.uploads == false)
    }

    @Test func aBackgroundWakeWithNobodyOpenUploadsNothing() async {
        let kept = BackgroundSyncHost.ritmus
        BackgroundSyncHost.ritmus = nil
        defer { BackgroundSyncHost.ritmus = kept }
        #expect(await BackgroundSyncHost.syncIncremental() == false)
    }
}
