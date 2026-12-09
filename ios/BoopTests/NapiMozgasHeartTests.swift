import Foundation
import Testing
import BoopCore
@testable import Boop

@MainActor
struct NapiMozgasHeartTests {
    @Test func chartLabelNamesAveragePeakAndTopZone() {
        let t0 = Date(timeIntervalSince1970: 0)
        let heart = MovementBlock.Heart(
            maxHr: 196,
            points: [.init(at: t0, bpm: 140), .init(at: t0.addingTimeInterval(300), bpm: 160)],
            zones: [.init(zone: 1, seconds: 0), .init(zone: 2, seconds: 0), .init(zone: 3, seconds: 600),
                    .init(zone: 4, seconds: 300), .init(zone: 5, seconds: 0)],
            recovery1min: nil)
        #expect(NapiMozgasHeartSection.chartLabel(heart) == "Pulzus: átlag 150, csúcs 160, a legtöbb idő a 3-as zónában")
    }

    @Test func zoneOrdinalsTakeTheRightSuffix() {
        #expect((1...5).map(NapiMozgasHeartSection.zoneOrdinal) == ["1-es", "2-es", "3-as", "4-es", "5-ös"])
    }
}
