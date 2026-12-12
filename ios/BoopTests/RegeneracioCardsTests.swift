import Foundation
import Testing
import BoopCore
@testable import Boop

/// The Regeneráció page's breakdown and the check-in summary's row (`mezo-r36n9.288.21`). Invented numbers.
@MainActor
struct RegeneracioCardsTests {
    private func brief(score: Int? = 72, caption: String? = nil, block: Bool = true, checkin: Int? = -4) throws -> Brief {
        let n = score.map(String.init) ?? "null"
        let regen = block ? #""regeneracio":{"state":"ok","usedSignals":3,"possibleSignals":4,"sleepWeekAvgMin":409,"sleepTargetMin":480,"contributors":[{"key":"alvas","label":"Alvás","points":6,"detail":"d","status":"used"},{"key":"checkin","label":"Reggeli kérdések","points":\#(checkin.map(String.init) ?? "null"),"detail":"d","status":"used"}]},"# : ""
        let json = #"""
        {"date":"2026-12-12","generatedAt":"2026-12-12T05:30:00Z","state":"good","nightsKnown":20,
         "metrics":[{"key":"forma","score":\#(n),"display":"x","caption":\#(caption.map { "\"\($0)\"" } ?? "null"),"headline":"Jó alap","sentence":"Rendben."}],
         "brief":[],"energy":{"hourly":[],"dipHour":null},"tonightTip":"t","nextMealTip":null,"conflict":null,\#(regen)
         "day":{"sleep":null,"bedtimeTarget":null,"deepSleepWeek":[],"restingHrWeek":[],
           "steps":null,"stepsGoal":10000,"activeKcal":null,"session":null,"meals":[],
           "kcalSoFar":0,"kcalTarget":2400,"proteinG":0,"proteinTarget":150,"carbsG":0,"fatG":0,
           "checkins":[],"intention":{"creed":null,"foci":[]},"observations":[],
           "calendar":{"count":0,"busySlots":[]},"recovery":null}}
        """#
        return try Brief(json: Data(json.utf8))
    }

    private func content(_ b: Brief?, vitals: [VitalKind: VitalReading] = [:]) -> ScoreDetailContent {
        ScoreDetailContent(kind: .regeneracio, brief: b, vitals: vitals, vitalsUnavailable: true)
    }

    @Test func theBreakdownReplacesTheEmptyHrvCardWithTheWeeksSleep() throws {
        let c = content(try brief())
        #expect(c.breakdown != nil)
        #expect(c.values.map(\.title) == ["Alvás · 7 nap", "Nyugalmi pulzus"])
        #expect(c.values[0].value == "6\u{00A0}ó\u{00A0}49\u{00A0}p")
        #expect(c.values[0].note == "átlag, a célod 8\u{00A0}ó")
        #expect(c.trends.map(\.title) == ["Nyugalmi pulzus · 30 nap"])
        #expect(c.baseline.isEmpty) // the headline is already in the dial
        #expect(c.week == nil)
    }

    @Test func hrvReturnsWhenADeviceSendsIt() throws {
        let hrv = VitalReading(kind: .hrv, today: 60, series: [58, 60], normal: nil, calibrating: nil)
        let c = content(try brief(), vitals: [.hrv: hrv])
        #expect(c.week?.title == "Nyugalmi HRV")
        #expect(c.trends.count == 2)
    }

    /// The new app over yesterday's cached brief, or over the older server: the page as before, no empty card.
    @Test func withoutTheBlockThePageIsAsBefore() throws {
        let c = content(try brief(block: false))
        #expect(c.breakdown == nil)
        #expect(c.values.map(\.title) == ["Nyugalmi HRV", "Nyugalmi pulzus"])
        #expect(c.baseline == "Jó alap")
    }

    @Test func anEstimateSaysSoUnderTheDial() throws {
        #expect(content(try brief(caption: "Becslés, 2 adatból")).baseline == "Becslés, 2 adatból")
    }

    @Test func noScoreSaysWhatToDoOnce() throws {
        let c = content(try brief(score: nil))
        #expect(c.whyNoData?.contains("beírod a tegnapi alvásod") == true)
        #expect(c.reading == nil)
        #expect(content(nil).whyNoData != nil)
    }

    @Test func pointsAreSignedAndAMissingOneIsADash() {
        #expect([4, -4, 0, nil].map(RegeneracioSumCard.pointsText) == ["+4", "−4", "0", "–"])
        #expect(RegeneracioSumCard.art("hrv") == "ikon-recovery")
    }

    @Test(arguments: [(-4, "A reggeli válaszaid 4 ponttal vitték lejjebb"), (3, "A reggeli válaszaid 3 ponttal vitték feljebb"),
                      (0, "A reggeli válaszaid nem mozdították")])
    func theCheckinSummarySaysWhatItMoved(points: Int, note: String) throws {
        let row = try #require(CheckinSummaryModel.stats(brief: try brief(checkin: points), week: [:]).first { $0.id == "forma" })
        #expect(row.title == "Regeneráció")
        #expect(row.value == "72")
        #expect(row.note == note)
    }

    @Test func withoutAnAnswerTheSummaryKeepsTheHeadline() throws {
        #expect(CheckinSummaryModel.stats(brief: try brief(checkin: nil), week: [:]).first { $0.id == "forma" }?.note == "Jó alap")
    }

    /// The page opens before the server has the answers; the re-read brief brings what they moved.
    @Test func theSummaryFollowsTheReReadBrief() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("regen-summary-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let at = Date(timeIntervalSince1970: 1_797_057_000)
        let env = RitmusEnvironment(ledgerDirectory: root.appendingPathComponent("ledger"), outboxDirectory: root.appendingPathComponent("outbox"),
                                    sender: NoSender(), line: { _, _ in "" }, snapshot: { _ in CheckInSnapshotValue() },
                                    plans: nil, clock: { at }, calendar: .current)
        let c = LedgerCheckIn(id: UUID(), slot: "06:30", capturedAt: at, values: ["rested": 3])
        try env.ledger.saveCheckIn(c, date: "2026-12-12")
        func note(_ m: CheckinSummaryModel) -> String? {
            for case .computed(let rows) in m.infoCards { return rows.first { $0.id == "forma" }?.note }
            return nil
        }
        let m = CheckinSummaryModel(env: env, checkIn: c, date: "2026-12-12", brief: try brief(score: 76, checkin: nil))
        #expect(note(m) == "Jó alap")
        m.briefChanged(try brief(score: 72, checkin: -4))
        #expect(note(m) == "A reggeli válaszaid 4 ponttal vitték lejjebb")
        m.briefChanged(nil)
        #expect(note(m) == "A reggeli válaszaid 4 ponttal vitték lejjebb")
        env.retire()
    }
}

private struct NoSender: OutboxSender {
    func send(_ item: OutboxItem) async -> OutboxSendResult { .sent(nil) }
}
