import Foundation
import Testing
import RpgCore
@testable import Rpg

/// Why Indítás cannot start (mezo-r36n9.250): an unread plan is „not reachable", never a rest day.
struct EdzesStartRefusalTests {
    @Test func noPlanReadIsNotReachableNotRest() {
        #expect(EdzesRoom.startRefusal(workout: nil, sportLine: "Röpi 18:00", doneToday: false)
                == "A mai edzéstervet nem érem el, így nem tudom elindítani.")
    }

    @Test func aRestDaySaysRestOrTheSport() {
        #expect(EdzesRoom.startRefusal(workout: TodayWorkout(), sportLine: nil, doneToday: false)
                == "Ma nincs mit elkezdeni — a mezociklusod szerint pihenőnap.")
        #expect(EdzesRoom.startRefusal(workout: TodayWorkout(), sportLine: "Röpi 18:00", doneToday: false)
                == "Ma nincs edzőtermi edzés — ma sport van: Röpi 18:00.")
    }

    @Test func aDoneDayRefusesAndAPlannedDayStarts() {
        let day = TodayWorkout(templateSessionId: UUID())
        #expect(EdzesRoom.startRefusal(workout: day, sportLine: nil, doneToday: true)
                == "A mai edzés már megvolt — a szerver nem indít belőle másodikat.")
        #expect(EdzesRoom.startRefusal(workout: day, sportLine: nil, doneToday: false) == nil)
    }
}
