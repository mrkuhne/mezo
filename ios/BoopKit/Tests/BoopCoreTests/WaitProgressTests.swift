import Foundation
import Testing
@testable import BoopCore

/// The waiting progress a result carries while it is not ready (mezo-r36n9.526). Invented figures.
@Suite struct WaitProgressTests {
    private func decode(_ json: String) throws -> WaitProgress {
        try JSONDecoder().decode(WaitProgress.self, from: Data(json.utf8))
    }

    @Test func decodesTheCountsAndTheirUnits() throws {
        let w = try decode(#"{"state":"collecting","counts":[{"have":4,"need":5,"unit":"shortNight"},{"have":10,"need":10,"unit":"otherNight"}]}"#)
        #expect(w.state == .collecting)
        #expect(w.counts == [.init(have: 4, need: 5, unit: .shortNight), .init(have: 10, need: 10, unit: .otherNight)])
        #expect(w.isShort)
    }

    @Test func haveNeverExceedsNeed() throws {
        let w = try decode(#"{"state":"collecting","counts":[{"have":15,"need":14,"unit":"day"}]}"#)
        #expect(w.counts.first?.have == 14)
        #expect(!w.isShort)   // every count is full: not drawn as waiting
    }

    @Test func aNeedOfZeroBecomesOneAndANegativeHaveZero() throws {
        let w = try decode(#"{"state":"collecting","counts":[{"have":-3,"need":0,"unit":"night"}]}"#)
        #expect(w.counts.first == .init(have: 0, need: 1, unit: .night))
        #expect(w.counts.first?.need == 1)
    }

    @Test func anUnknownUnitFromANewerServerIsKeptAsUnknown() throws {
        let w = try decode(#"{"state":"collecting","counts":[{"have":2,"need":9,"unit":"moonPhase"}]}"#)
        #expect(w.counts.first?.unit == .unknown)
        #expect(waitUnitWord(.unknown) == "")
    }

    @Test func noFindingCarriesNoCounts() throws {
        let w = try decode(#"{"state":"noFinding","counts":[{"have":1,"need":2,"unit":"day"}]}"#)
        #expect(w.state == .noFinding)
        #expect(w.counts.isEmpty)
        #expect(w.isShort)
        #expect(try decode(#"{"state":"noFinding"}"#).counts.isEmpty)
    }

    @Test func anUnknownStateFromANewerServerReadsAsNoWait() {
        #expect((try? decode(#"{"state":"paused","counts":[]}"#)) == nil)
        #expect(WaitProgress(state: "paused", counts: []) == nil)
        #expect(WaitProgress(state: "collecting", counts: [])?.state == .collecting)
    }

    @Test func aPhoneCountedRowUsesTheSameShape() {
        let w = WaitProgress.collecting(have: 9, need: 7, .night)
        #expect(w == WaitProgress(state: .collecting, counts: [.init(have: 7, need: 7, unit: .night)]))
    }

    @Test func everyUnitHasItsHungarianWord() {
        #expect(waitUnitWord(.night) == "éjszaka")
        #expect(waitUnitWord(.day) == "nap")
        #expect(waitUnitWord(.closedDay) == "lezárt nap")
        #expect(waitUnitWord(.trainingDay) == "edzésnap")
        #expect(waitUnitWord(.weighIn) == "mérés")
        #expect(waitUnitWord(.measurement) == "mérés")
        #expect(waitUnitWord(.repetition) == "ismétlés")
        #expect(waitUnitWord(.prediction) == "jóslat")
        #expect(waitUnitWord(.week) == "hét")
        #expect(waitUnitWord(.shortNight) == "rövid éjszaka")
        #expect(waitUnitWord(.otherNight) == "többi éjszaka")
        for unit in WaitProgress.Unit.allCases where unit != .unknown { #expect(!waitUnitWord(unit).isEmpty) }
    }
}

@MainActor @Suite struct NewMarkStoreTests {
    private func defaults() -> UserDefaults {
        let name = "newmark-\(UUID().uuidString)"
        let d = UserDefaults(suiteName: name)!
        d.removePersistentDomain(forName: name)
        return d
    }

    @Test func aPlaceThatWasReadyFromTheStartIsNeverNew() {
        let s = NewMarkStore(defaults: defaults(), userKey: "u1")
        #expect(!s.isNew("terheles.week"))
        s.seen("terheles.week")
        #expect(!s.isNew("terheles.week"))
    }

    @Test func aSeenWaitMakesTheFirstResultNewUntilItWasLookedAt() {
        let d = defaults()
        let s = NewMarkStore(defaults: d, userKey: "u1")
        s.sawWaiting("terheles.week")
        #expect(s.isNew("terheles.week"))
        #expect(NewMarkStore(defaults: d, userKey: "u1").isNew("terheles.week"))   // survives a relaunch
        s.seen("terheles.week")
        #expect(!s.isNew("terheles.week"))
        #expect(!s.isNew("capacity.patterns"))
    }

    @Test func waitingAgainAfterAResultMarksTheNextResultToo() {
        let s = NewMarkStore(defaults: defaults(), userKey: "u1")
        s.sawWaiting("rutin.shortNight"); s.seen("rutin.shortNight")
        s.sawWaiting("rutin.shortNight")
        #expect(s.isNew("rutin.shortNight"))
    }

    @Test func eachUserHasTheirOwnMarks() {
        let d = defaults()
        NewMarkStore(defaults: d, userKey: "u1").sawWaiting("terheles.week")
        #expect(!NewMarkStore(defaults: d, userKey: "u2").isNew("terheles.week"))
    }
}
