import Foundation
import Testing
@testable import BoopCore

/// The waiting progress a result carries while it is not ready (mezo-r36n9.526). Invented figures.
@Suite struct WaitProgressTests {
    @Test func theNumberWordIsTheRulesNumber() {
        #expect(waitNumberWord(2) == "Két")
        #expect(waitNumberWord(6) == "Hat")
        #expect(waitNumberWord(14) == "Tizennégy")
        // beyond the words there are: the digits, never a wrong word
        #expect(waitNumberWord(21) == "21")
        #expect(waitNumberWord(0) == "0")
    }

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

/// The six places the server sends a wait on, as the phone's models read them (mezo-r36n9.526). Invented figures.
@Suite struct WaitOnTheWireTests {
    private func brief(_ block: String) throws -> Brief { try Brief(json: Data(briefJSON(conflict: block).utf8)) }

    @Test func theBriefCarriesTheWeekAndThePulseWait() throws {
        let b = try brief(#""terheles":{"score":34,"targetMin":20,"targetMax":40,"state":"in","weekWait":{"state":"collecting","counts":[{"have":4,"need":6,"unit":"trainingDay"}]}},"regeneracio":{"state":"estimate","usedSignals":1,"possibleSignals":4,"contributors":[],"pulseWait":{"state":"collecting","counts":[{"have":3,"need":7,"unit":"night"}]}},"#)
        #expect(b.terheles?.weekWait == WaitProgress.collecting(have: 4, need: 6, .trainingDay))
        #expect(b.regeneracio?.pulseWait == WaitProgress.collecting(have: 3, need: 7, .night))
    }

    @Test func anOlderServerSendsNoWait() throws {
        let b = try brief(#""terheles":{"score":34,"targetMin":20,"targetMax":40,"state":"in"},"regeneracio":{"state":"ok","usedSignals":1,"possibleSignals":4,"contributors":[]},"#)
        #expect(b.terheles?.weekWait == nil)
        #expect(b.regeneracio?.pulseWait == nil)
    }

    @Test func aStateOrUnitThisAppDoesNotKnowNeverFailsTheBrief() throws {
        let b = try brief(#""terheles":{"score":34,"targetMin":20,"targetMax":40,"state":"in","weekWait":{"state":"paused","counts":[]}},"regeneracio":{"state":"ok","usedSignals":1,"possibleSignals":4,"contributors":[],"pulseWait":{"state":"collecting","counts":[{"have":1,"need":7,"unit":"heartbeat"}]}},"#)
        #expect(b.terheles != nil)
        #expect(b.terheles?.weekWait == nil)
        #expect(b.regeneracio?.pulseWait?.counts.first?.unit == .unknown)
    }

    @Test func theSeasonOverviewCarriesThePaceAndTheShortNightWait() throws {
        let json = EvadFixtures.overviewJSON()
            .replacingOccurrences(of: #""paceVerdict":"feasible"}"#,
                                  with: #""paceVerdict":"feasible","paceWait":{"state":"collecting","counts":[{"have":3,"need":4,"unit":"weighIn"}]}}"#)
            .replacingOccurrences(of: #""adherence":null,"#, with: #""adherence":null,"shortNightWait":{"state":"noFinding","counts":[]},"#)
        let o = try JSONDecoder().decode(EvadOverview.self, from: Data(json.utf8))
        #expect(o.weight.paceWait == WaitProgress.collecting(have: 3, need: 4, .weighIn))
        #expect(o.shortNightWait == WaitProgress(state: .noFinding, counts: []))
        // the page cache keeps them
        let again = try JSONDecoder().decode(EvadOverview.self, from: JSONEncoder().encode(o))
        #expect(again.weight.paceWait == o.weight.paceWait)
        #expect(again.shortNightWait == o.shortNightWait)
        let old = try JSONDecoder().decode(EvadOverview.self, from: Data(EvadFixtures.overviewJSON().utf8))
        #expect(old.weight.paceWait == nil)
        #expect(old.shortNightWait == nil)
    }

    @Test func theCapacityWeekCarriesThePatternsWait() throws {
        let json = #"{"monday":"2026-11-23","days":[],"proposals":[],"adjustments":[],"patterns":[],"patternsWait":{"state":"collecting","counts":[{"have":9,"need":14,"unit":"day"},{"have":2,"need":5,"unit":"closedDay"}]}}"#
        let w = try PlanJSON.decoder.decode(KapacitasWeek.self, from: Data(json.utf8))
        #expect(w.patternsWait?.counts == [.init(have: 9, need: 14, unit: .day), .init(have: 2, need: 5, unit: .closedDay)])
        let odd = #"{"monday":"2026-11-23","days":[],"proposals":[],"patternsWait":"soon"}"#
        #expect(try PlanJSON.decoder.decode(KapacitasWeek.self, from: Data(odd.utf8)).patternsWait == nil)
    }
}

/// The capacity's two waits in words, for the pages that are not in the new look yet (mezo-r36n9.526).
@Suite struct CapacityWaitLineTests {
    private func week(patterns: String = "[]", wait: String?) throws -> KapacitasWeek {
        let json = #"{"monday":"2026-11-23","days":[],"proposals":[],"adjustments":[],"patterns":\#(patterns)\#(wait.map { #","patternsWait":"# + $0 } ?? "")}"#
        return try PlanJSON.decoder.decode(KapacitasWeek.self, from: Data(json.utf8))
    }

    @Test func whileLearningThePatternsBlockSaysWhatItHasOfWhatItNeeds() throws {
        let w = try week(wait: #"{"state":"collecting","counts":[{"have":9,"need":14,"unit":"day"},{"have":2,"need":5,"unit":"closedDay"}]}"#)
        #expect(kapacitasPatternsWaitLine(w) == "9 / 14 nap, 2 / 5 lezárt nap. Figyelem, mi szokott sok lenni neked.")
    }

    @Test func onceLearnedWithoutAPatternItSaysNothingWasFound() throws {
        #expect(kapacitasPatternsWaitLine(try week(wait: #"{"state":"noFinding","counts":[]}"#)) == "Megnéztem, egyelőre nem látok összefüggést.")
    }

    @Test func aShownPatternOrAnOlderServerLeavesTheBlockAsItWas() throws {
        let shown = try week(patterns: #"[{"key":"k","line":"L","evidence":3}]"#, wait: #"{"state":"noFinding","counts":[]}"#)
        #expect(kapacitasPatternsWaitLine(shown) == nil)
        #expect(kapacitasPatternsWaitLine(try week(wait: nil)) == nil)
    }

    @Test func theLineNeverCountsDown() throws {
        let w = try week(wait: #"{"state":"collecting","counts":[{"have":13,"need":14,"unit":"day"}]}"#)
        let line = try #require(kapacitasPatternsWaitLine(w))
        #expect(!line.contains("még") && !line.contains("múlva"))
    }
}
