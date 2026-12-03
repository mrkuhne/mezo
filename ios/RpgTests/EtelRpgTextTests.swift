import Testing
@testable import Rpg

/// Étel in the RPG app (mezo-r36n9.247.2, step 8): texts point at the Boop app for what lives there.
struct EtelRpgTextTests {
    @Test func theSeasonIsStartedInBoop() {
        #expect(EtelText.noSeason.contains("Boop appban"))
        #expect(!EtelText.noSeason.localizedCaseInsensitiveContains("mezo"))
    }

    @Test func aReminderRowSaysWhereTheSwitchIs() {
        #expect(BedtimeText.switchOff.contains("völgy beállításaiban"))
    }
}
