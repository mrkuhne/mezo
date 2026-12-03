import Testing
import RpgCore
import RpgDesign
@testable import Rpg

/// Energia in the RPG app (mezo-r36n9.247.2, step 7): the brief's rounds are named in Hungarian, a round saved since
/// the brief (here or in Boop) counts as done, and a check-in without a watch reading shows no empty watch row.
struct EnergiaRoundTests {
    @Test func theBriefsRoundsHaveHungarianNames() {
        #expect(CheckinDone.slotName(Brief.Checkin.Slot.morning) == "Reggel")
        #expect(CheckinDone.slotName(Brief.Checkin.Slot.midday) == "Délben")
        #expect(CheckinDone.slotName(Brief.Checkin.Slot.afternoon) == "Délután")
        #expect(CheckinDone.slotName(Brief.Checkin.Slot.evening) == "Este")
    }

    @Test func aRoundSavedSinceTheBriefIsDone() {
        let saved: Set<String> = [CheckInMoment.reggel.slotId]
        #expect(checkinDone(slot: .morning, done: false, doneSlots: saved))
        #expect(!checkinDone(slot: .midday, done: false, doneSlots: saved))
        #expect(checkinDone(slot: .midday, done: true, doneSlots: []))
        #expect(!checkinDone(slot: .evening, done: false, doneSlots: saved), "the evening round is not a check-in moment")
        #expect(CheckinDone.slotId(.afternoon) == CheckInMoment.delutan.slotId)
    }

    @Test func noWatchReadingIsEmpty() {
        #expect(CheckInSnapshotFigures().isEmpty)
        #expect(!CheckInSnapshotFigures(steps: "1 200").isEmpty)
    }

    @Test func theRemindersPageSaysWhenTheSwitchIsOff() {
        #expect(EmlekeztetokText.switchOff.contains("völgy beállításaiban"))
        #expect(!EmlekeztetokText.switchOff.localizedCaseInsensitiveContains("mezo"))
    }
}
