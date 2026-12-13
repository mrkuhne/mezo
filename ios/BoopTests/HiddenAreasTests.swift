import Testing
import BoopCore
import BoopDesign
@testable import Boop

/// The redesign's one route guard (`mezo-r36n9.288.3`, spec §5.1, §8): hidden areas open nothing, the core rooms land
/// on their new tab.
struct HiddenAreasTests {
    @Test func hiddenRoomsAreUnreachable() {
        for hue: Hue in [.penz, .level, .evad, .pulzus, .forma] {
            #expect(HiddenAreas.isHidden(hue), "\(hue)")
            #expect(shellPlace(for: .room(RoomEntry(hue))) == nil, "\(hue)")
        }
    }

    @Test func oldTervKeyOpensNothing() {
        #expect(shellPlace(for: homeDestination(restored: "terv")) == nil)
    }

    @Test func coreRoomsLandOnTheirTab() {
        #expect(shellPlace(for: .room(RoomEntry(.mozgas))) == .tab(.edzes))
        // Kavics (mezo-r36n9.435): food is a main tab; a deeper food page opens over it
        #expect(shellPlace(for: .room(RoomEntry(.fuel))) == .tab(.etel))
        #expect(shellPlace(for: .room(RoomEntry(.fuel, sub: "lista"))) == .room(RoomEntry(.fuel, sub: "lista"), over: .etel))
        #expect(shellPlace(for: .room(RoomEntry(.alvas))) == .room(RoomEntry(.alvas), over: .test))
        #expect(shellPlace(for: .room(RoomEntry(.suly))) == .room(RoomEntry(.suly), over: .test))
        #expect(shellPlace(for: .nap(.napok)) == .tab(.naplo))
        #expect(shellPlace(for: .home) == .tab(.ma))
        #expect(shellPlace(for: .chat) == .chat)
        #expect(!HiddenAreas.isHidden(Hue.fuel) && !HiddenAreas.isHidden(Hue.mozgas))
    }

    @Test func capturePenzRemindersAndRecipesAreHidden() {
        #expect(HiddenAreas.isHidden(CapturePick.penzExpense))
        #expect(HiddenAreas.isHidden(CapturePick.reminder))
        #expect(!HiddenAreas.isHidden(CapturePick.quick(.water)))
        #expect(!HiddenAreas.isHidden(CapturePick.area(.mozgas)))
    }

    /// Kaja (`mezo-r36n9.288.8`): recipes and the pantry are visible again; the weekly menu too (`mezo-r36n9.417`).
    @Test func recipesPantryAndTheMenuAreBack() {
        #expect(!HiddenAreas.isHidden(HiddenArea.menu))
        #expect(!HiddenAreas.isHidden(CapturePick.meal(.recipe, text: "")))
        #expect(!HiddenAreas.isHidden(CapturePick.meal(.pantry, text: "")))
    }

    @Test func widgetsShowNoReminderWhileHidden() {
        var f = ReminderFile()
        f.reminders = [Reminder(title: "Víz", hour: 9, minute: 0, repeats: .daily)]
        #expect(HiddenAreas.widgetReminders(f).reminders.isEmpty)
    }
}
