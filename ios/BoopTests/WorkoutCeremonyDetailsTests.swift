import BoopCore
import Foundation
import Testing
@testable import Boop

/// Ceremony page 2: the local gym block until the server's day answer brings this session's own block.
@MainActor
struct WorkoutCeremonyDetailsTests {
    let start = Date(timeIntervalSince1970: 1_800_000_000)

    var local: MovementBlock {
        MovementBlock(id: "gym:local", kind: .gym, startAt: start, minutes: 60, stars: 4, verdict: "Jó edzés.", volumeKg: 8000)
    }

    func day(_ blocks: [MovementBlock]) -> DayMovement {
        DayMovement(date: "2027-01-15", workoutCount: blocks.count, movementMinutes: 60, burned: nil,
                    muscular: .init(volumeKg: 8000, loadKg: 8000, ratio: nil, level: nil, basisDays: 0, bodyweightKnown: true),
                    cardio: nil, muscles: [], crossEffects: [], blocks: blocks)
    }

    @Test func detailsUseServerBlock_whenDayAnswerHasSession() {
        let server = MovementBlock(id: "gym:abc", kind: .gym, startAt: start.addingTimeInterval(40), minutes: 60,
                                   device: .huawei, comparison: .init(date: "2027-01-08", volumePct: 6, repsDelta: 4, minutesDelta: nil))
        let other = MovementBlock(id: "sport:x", kind: .sport, startAt: start.addingTimeInterval(20), minutes: 30)
        let picked = WorkoutCeremonyDetails.pick(local: local, day: day([other, server]), sessionStart: start)
        #expect(picked.id == "gym:abc")
        #expect(picked.comparison != nil && picked.device == .huawei)
        // The server had no stars yet: the close's own stay.
        #expect(picked.stars == 4 && picked.verdict == "Jó edzés.")
    }

    @Test func detailsKeepLocalBlock_whenOffline() {
        #expect(WorkoutCeremonyDetails.pick(local: local, day: nil, sessionStart: start) == local)
        let far = MovementBlock(id: "gym:old", kind: .gym, startAt: start.addingTimeInterval(-3 * 3600), minutes: 50)
        #expect(WorkoutCeremonyDetails.pick(local: local, day: day([far]), sessionStart: start) == local)
    }

    @Test func detailsShowMuscleCardUntilSummaryArrives() {
        #expect(!WorkoutCeremonyDetails.showsSummary(nil))
        #expect(WorkoutCeremonyDetails.showsSummary(day([local])))
        // A day answer that does not hold the workout yet (no block) keeps the muscle card.
        #expect(!WorkoutCeremonyDetails.showsSummary(day([])))
    }
}
