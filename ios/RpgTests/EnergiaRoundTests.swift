import Foundation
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

    @Test func theEveningRoundIsNeverDueInTheRpgApp() throws {
        let checkins = #"[{"slot":"morning","time":"08:00","done":true,"summary":null},"# +
            #"{"slot":"evening","time":"21:00","done":false,"summary":null}]"#
        let json = #"""
        {"date":"2026-11-24","generatedAt":"2026-11-24T05:30:00Z","state":"good","nightsKnown":9,
         "metrics":[],"brief":[],"energy":{"hourly":[],"dipHour":null},"tonightTip":"t","nextMealTip":null,"conflict":null,
         "day":{"sleep":null,"bedtimeTarget":null,"deepSleepWeek":[],"restingHrWeek":[],
           "steps":null,"stepsGoal":10000,"activeKcal":null,"session":null,"meals":[],
           "kcalSoFar":0,"kcalTarget":2400,"proteinG":0,"proteinTarget":150,"carbsG":0,"fatG":0,
           "checkins":\#(checkins),"intention":{"creed":null,"foci":[]},"observations":[],
           "calendar":{"count":0,"busySlots":[true,false,false,true]},"recovery":null}}
        """#
        let brief = try Brief(json: Data(json.utf8))
        #expect(brief.day.checkins.count == 2)
        #expect(rpgCheckins(brief).map(\.slot) == [.morning])   // the evening close is Boop's (#182)
        #expect(areaTabs(.pulzus, brief: brief).badges["Ma"] == 0)
    }
}
