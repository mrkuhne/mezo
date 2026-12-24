import Foundation
import Testing
import BoopCore
import BoopDesign
@testable import Boop

/// The waiting places' pure builders (mezo-r36n9.526): below the rule the count, at the rule no wait. Invented figures.
@MainActor
struct WaitPlacesTests {
    // MARK: Terhelés · the last 7 days (row 12)

    private func brief(_ terheles: String) throws -> Brief {
        let json = #"""
        {"date":"2026-11-24","generatedAt":"2026-11-24T05:30:00Z","state":"good","nightsKnown":20,
         "metrics":[],"brief":[],"energy":{"hourly":[],"dipHour":null},"tonightTip":"t","nextMealTip":null,"conflict":null,\#(terheles)
         "day":{"sleep":null,"bedtimeTarget":null,"deepSleepWeek":[],"restingHrWeek":[],
           "steps":null,"stepsGoal":10000,"activeKcal":null,"session":null,"meals":[],
           "kcalSoFar":0,"kcalTarget":2400,"proteinG":0,"proteinTarget":150,"carbsG":0,"fatG":0,
           "checkins":[],"intention":{"creed":null,"foci":[]},"observations":[],
           "calendar":{"count":0,"busySlots":[]},"recovery":null}}
        """#
        return try Brief(json: Data(json.utf8))
    }

    private func week(_ terheles: String) throws -> ScoreDetailContent.Value? {
        ScoreDetailContent(kind: .terheles, brief: try brief(terheles), vitals: [:], vitalsUnavailable: true).week
    }

    @Test func theWeekSaysTheTrainingDaysItHasOfTheSixItNeeds() throws {
        let w = try #require(try week(#""terheles":{"score":73,"state":"learning","personal":true,"week":null,"weekWait":{"state":"collecting","counts":[{"have":4,"need":6,"unit":"trainingDay"}]}},"#))
        #expect(w.wait == WaitProgress.collecting(have: 4, need: 6, .trainingDay))
        #expect(w.value == nil)
        #expect(w.waitSentence == "Hat edzésnap után a szokásos hetedhez mérlek.")
        // the classic page reads the same in words, and no countdown
        #expect(w.note == "4 / 6 edzésnap. Hat edzésnap után a szokásos hetedhez mérlek.")
        #expect(!w.note.contains("legalább"))
    }

    @Test func aReadyWeekHasNoWait() throws {
        let w = try #require(try week(#""terheles":{"score":73,"state":"in","personal":true,"week":{"percent":104,"state":"usual"}},"#))
        #expect(w.wait == nil)
        #expect(w.value == "104")
    }

    @Test func anOlderServerKeepsTheOldSentence() throws {
        let w = try #require(try week(#""terheles":{"score":73,"state":"learning","personal":false,"week":null},"#))
        #expect(w.wait == nil)
        #expect(w.note.contains("legalább 6 napon"))
    }

    // MARK: Test · the health card and the body composition (rows 1, 2)

    private func state(vitals: [VitalKind: VitalReading] = [:], sparse: [SparseKind: SparseReading] = [:]) -> TestState {
        testState(TestTabTests.inputs(vitals: vitals, sparse: sparse), load: .ready, brief: nil, today: "2026-12-07",
                  sulyProblem: false, sulyAge: nil)
    }

    @Test func theHealthCardCountsTheDaysOfTheWeekItLearnsFrom() {
        let s = state(vitals: [.hrv: TestTabTests.reading(.hrv, today: 50, normal: nil)])
        #expect(s.hero.headline == "Még tanulom a szokásodat")
        #expect(s.hero.wait == WaitProgress.collecting(have: 3, need: 7, .day))
        #expect(s.hero.sentence == "3 / 7 nap. Hét nap után látom, mi nálad a szokásos.")
    }

    @Test func aLearnedVitalLeavesNoWaitOnTheHealthCard() {
        let s = state(vitals: [.hrv: TestTabTests.reading(.hrv, today: 50, normal: 40...60)])
        #expect(s.hero.wait == nil)
    }

    @Test func theBodyCompositionCountsItsMeasurements() {
        let fat = SparseReading(kind: .bodyFat, latest: 22, ageDays: 1, series: [23, 22], normal: nil, calibrating: .init(have: 2, need: 5))
        let comp = state(sparse: [.bodyFat: fat]).groups.first { $0.id == "comp" }
        #expect(comp?.wait == WaitProgress.collecting(have: 2, need: 5, .measurement))
        #expect(comp?.waitSentence == "Öt mérés után mutatom, merre tart a tested összetétele.")
        #expect(comp?.metrics.first?.status?.text == "Még tanulom · 2 / 5 mérés")
        let ready = SparseReading(kind: .bodyFat, latest: 22, ageDays: 1, series: [22, 22, 22, 22, 22, 22], normal: 21...23, calibrating: nil)
        #expect(state(sparse: [.bodyFat: ready]).groups.first { $0.id == "comp" }?.wait == nil)
        #expect(state().groups.first { $0.id == "comp" }?.wait == nil)
    }

    // MARK: Edzés · the load dials (row 8)

    @Test func theDialCountsTheWeeksItLearnedFrom() {
        let learning = EdzesFulBuild.dial("Izom", value: 300, history: [0, 280, 0, 310])
        #expect(learning.status == .calibrating)
        #expect(learning.learnedWeeks == 2)
        #expect(learning.accessibility == "Izom terhelés 300, még tanulom a szokásod: 2 megvan a 3 hét közül")
        #expect(EdzesFulBuild.dial("Izom", value: 330, history: [300, 280, 320, 300]).learnedWeeks == nil)
    }

    // MARK: Rutin · sleep and food (row 14)

    private func overview(wait: [String: Any]?, withInsight: Bool) throws -> EvadOverview {
        var o = EvadPreviewModel(state: "full").overview()
        o["insights"] = withInsight ? [["key": "short_night_intake", "title": "Alvás és étel", "body": "Rövid éjszaka után többet eszel."]] : []
        if let wait { o["shortNightWait"] = wait }
        return try JSONDecoder().decode(EvadOverview.self, from: JSONSerialization.data(withJSONObject: o))
    }

    @Test func theSleepPageShowsTheTileWhileTheNoteIsMissing() throws {
        let counts: [[String: Any]] = [["have": 3, "need": 5, "unit": "shortNight"], ["have": 10, "need": 10, "unit": "otherNight"]]
        let o = try overview(wait: ["state": "collecting", "counts": counts], withInsight: false)
        #expect(PRutinLines.shortNightWait(o)?.counts.map(\.have) == [3, 10])
        #expect(PRutinLines.shortNightState(o) == true)
    }

    /// The tile was shown, so a note that arrives later is new to him.
    @Test func nothingFoundIsSaidAndIsRememberedAsShown() throws {
        let o = try overview(wait: ["state": "noFinding", "counts": [[String: Any]]()], withInsight: false)
        #expect(PRutinLines.shortNightWait(o)?.state == .noFinding)
        #expect(PRutinLines.shortNightState(o) == true)
    }

    @Test func theSentencesNameTheRulesOwnNumber() {
        #expect(PRutinLines.paceWaitSentence(.collecting(have: 1, need: 4, .weighIn)) == "Négy mérés után megmondom, a terv szerint haladsz-e.")
        #expect(PRutinLines.paceWaitSentence(.collecting(have: 1, need: 6, .weighIn)).hasPrefix("Hat mérés után"))
        #expect(PScoreDetailPage.pulseWaitSentence(.collecting(have: 3, need: 7, .night)) == "Hét éjszaka után a saját szokásos pulzusodhoz mérlek.")
        #expect(PScoreDetailPage.pulseWaitSentence(.collecting(have: 3, need: 7, .day)) == "Hét nap után a saját szokásos pulzusodhoz mérlek.")
        #expect(PScoreDetailPage.pulseWaitSentence(.collecting(have: 3, need: 5, .measurement)) == "Öt mérés után a saját szokásos pulzusodhoz mérlek.")
    }

    @Test func theNoteTakesTheTilesPlace() throws {
        let o = try overview(wait: ["state": "noFinding", "counts": [[String: Any]]()], withInsight: true)
        #expect(PRutinLines.shortNightWait(o) == nil)
        #expect(PRutinLines.shortNightState(o) == false)
        let old = try overview(wait: nil, withInsight: false)
        #expect(PRutinLines.shortNightWait(old) == nil)
        #expect(PRutinLines.shortNightState(old) == nil)
    }

    // MARK: The bridge to the kit

    @Test func theKitCountCarriesTheHungarianUnit() {
        #expect(PCWaitCount(.init(have: 4, need: 6, unit: .trainingDay)) == PCWaitCount(have: 4, need: 6, unit: "edzésnap"))
        #expect(PCWaitTile.State(WaitProgress(state: .noFinding, counts: [])) == .noFinding)
        #expect(PCWaitTile.State(.collecting(have: 2, need: 7, .night)) == .collecting([PCWaitCount(have: 2, need: 7, unit: "éjszaka")]))
    }

    // MARK: Súly · the weekly pace (row 9b)

    private func suly(rate: Double?, sufficiency: String, days: [String]) -> SulySnapshot {
        SulySnapshot(season: nil,
                     trend: SulyTrend(ewmaSeries: [], latestTrendKg: nil, weeklyRateKgPerWeek: rate, weeklyRatePctPerWeek: nil,
                                      last4wRateKgPerWeek: rate, dataSufficiency: sufficiency),
                     logs: days.enumerated().map { SulyLog(id: "l\($0.offset)", date: $0.element, kg: 80) },
                     fatPct: [], leanKg: [], fetchedAt: Date(timeIntervalSince1970: 0))
    }

    /// The server answers a zero pace with `none` while there are fewer than two weigh-in days: that is no pace.
    @Test func theWeeklyPaceWaits_whenTheServerSaysThereIsNoneYet() {
        let one = suly(rate: 0, sufficiency: "none", days: ["2026-11-20"])
        #expect(PSulyPace.rate(one) == nil)
        #expect(PSulyPace.wait(one) == WaitProgress.collecting(have: 1, need: 2, .measurement))
        let none = suly(rate: 0, sufficiency: "none", days: [])
        #expect(PSulyPace.wait(none) == WaitProgress.collecting(have: 0, need: 2, .measurement))
    }

    @Test func theWeeklyPaceShows_fromTwoWeighInDays() {
        let two = suly(rate: -0.3, sufficiency: "provisional", days: ["2026-11-20", "2026-11-21"])
        #expect(PSulyPace.rate(two) == -0.3)
        #expect(PSulyPace.wait(two) == nil)
        // two readings on one day are one weigh-in day
        let sameDay = suly(rate: 0, sufficiency: "none", days: ["2026-11-20", "2026-11-20"])
        #expect(PSulyPace.wait(sameDay) == WaitProgress.collecting(have: 1, need: 2, .measurement))
        // no pace for another reason with two days: no count that would promise one
        let other = suly(rate: 0, sufficiency: "none", days: ["2026-11-20", "2026-11-21"])
        #expect(PSulyPace.rate(other) == nil)
        #expect(PSulyPace.wait(other) == nil)
    }
}
