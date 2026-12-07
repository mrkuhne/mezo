import Foundation
import Testing
@testable import BoopCore

/// The Ma page's Idővonal (`mezo-r36n9.288.3`).
struct DayTimelineTests {
    @Test func sleepFirstThenClockOrder() throws {
        var json = briefJSON()
        json = json.replacingOccurrences(of: #""day":{"#, with: #""day":{"sleep":{"bedtime":"23:12","wakeup":"06:58","totalMin":466,"hypnogram":[]},"bedtimeTarget":"22:30","#)
        let t = dayTimeline(try Brief(json: Data(json.utf8)))
        #expect(t.first?.kind == .sleep)
        #expect(t.first?.detail == "7 ó 46 p · ébredés 06:58")
        #expect(t.map(\.time).dropFirst() == ["08:00", "08:00", "17:30", "22:30"])
        #expect(t.last?.kind == .bedtime)
        #expect(t.last?.planned == true)
    }

    @Test func openCheckinIsPlanned() throws {
        let t = dayTimeline(try Brief(json: Data(briefJSON().utf8)))
        let c = t.first { $0.kind == .checkin }
        #expect(c?.planned == true)
        #expect(c?.title == "Reggeli check-in")
        #expect(t.first { $0.kind == .workout }?.detail == "55 perc · 1 gyakorlat")
    }
}
